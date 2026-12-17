// Delta FG (build 33): DeltaUNetBorrow.comp for the network port's D3D12 path (its DXIL kernels). The U-Net borrow: at
// 3X and up a later generated frame of a pair takes the U-Net output of the pair's first one, read where each texel's
// content was at the first frame's time (XeFG's flows of this frame, the warp's t0: toNext - toPrevious, times shift, in
// full resolution pixels) and interpolated into XeFG's output texture, as DeltaUNetBorrow.comp. Root signature of the
// U-Net's last conv with XeFG's skip and output textures (root parameter N is binding N of the SPIR-V kernel, 2 .. 5
// unused). Dispatch: (ceil(W / 8), ceil(H / 8), 1), a group of 64 covering an 8 x 8 tile.
// Compiled to DXIL with the Windows SDK's dxc by the workflow (xefg/kernels/build_unet_scale_dxil.py).

#define RS "RootConstants(num32BitConstants=12, b0), UAV(u1), SRV(t1), SRV(t2), SRV(t3), UAV(u0), DescriptorTable(SRV(t4)), DescriptorTable(UAV(u3))"

cbuffer Constants : register(b0) { uint W, H, srcW, srcH, srcWP, flowW, flowH, flowStride, fullW, fullH; float shift; };

RWByteAddressBuffer Src : register(u1);
ByteAddressBuffer Flows : register(t4); // XeFG's view
RWTexture2D<uint4> Dst : register(u3);  // XeFG's own UAV

uint4 At(int2 p)
{
	return Src.Load4((uint(p.y + 1) * srcWP + uint(p.x + 1)) * 16);
}

float4 FlowAt(int2 p)
{
	const uint2 v = Flows.Load2((uint(p.y) * flowStride + uint(p.x)) * 8);
	return float4(f16tof32(v.x), f16tof32(v.x >> 16), f16tof32(v.y), f16tof32(v.y >> 16));
}

// GLSL's unpackUnorm4x8 and packUnorm4x8
float4 Unpack(uint v)
{
	return float4(v & 0xffu, (v >> 8) & 0xffu, (v >> 16) & 0xffu, v >> 24) / 255.0;
}

uint Pack(float4 c)
{
	const uint4 b = uint4(round(saturate(c) * 255.0));
	return b.x | (b.y << 8) | (b.z << 16) | (b.w << 24);
}

[RootSignature(RS)]
[numthreads(64, 1, 1)]
void main(uint3 group : SV_GroupID, uint index : SV_GroupIndex)
{
	const uint2 p = group.xy * 8u + uint2(index & 7u, index >> 3u);
	if (p.x >= W || p.y >= H)
		return;

	// The full resolution pixel at the texel's centre, and the flows there as the warp interpolates them
	const float2 s = float2(fullW, fullH) / float2(W, H);
	const float2 pixel = (float2(p) + 0.5) * s - 0.5;
	const float2 fp = clamp(pixel, float2(0.0, 0.0), float2(fullW - 1u, fullH - 1u)) * float2(flowW - 1u, flowH - 1u) /
		float2(fullW - 1u, fullH - 1u);
	const float2 ff = floor(fp), ft = fp - ff;
	const int2 flast = int2(flowW, flowH) - 1;
	const int2 f0 = clamp(int2(ff), int2(0, 0), flast), f1 = clamp(int2(ff) + 1, int2(0, 0), flast);
	const float4 flow = lerp(lerp(FlowAt(f0), FlowAt(int2(f1.x, f0.y)), ft.x),
		lerp(FlowAt(int2(f0.x, f1.y)), FlowAt(f1), ft.x), ft.y);

	// Where that content was at the first frame's time, in the source's texels
	const float2 lent = pixel - shift * (flow.zw - flow.xy);
	const float2 f = (lent + 0.5) / s * float2(srcW, srcH) / float2(W, H) - 0.5;
	const float2 fl = floor(f), t = f - fl;
	const int2 last = int2(srcW, srcH) - 1;
	const int2 p0 = clamp(int2(fl), int2(0, 0), last), p1 = clamp(int2(fl) + 1, int2(0, 0), last);
	const uint4 s00 = At(p0), s10 = At(int2(p1.x, p0.y)), s01 = At(int2(p0.x, p1.y)), s11 = At(p1);
	const float4 w = float4((1.0 - t.x) * (1.0 - t.y), t.x * (1.0 - t.y), (1.0 - t.x) * t.y, t.x * t.y);
	uint4 o;
	[unroll] for (uint k = 0; k < 4; k++)
		o[k] = Pack(w.x * Unpack(s00[k]) + w.y * Unpack(s10[k]) + w.z * Unpack(s01[k]) + w.w * Unpack(s11[k]));
	Dst[p] = o;
}
