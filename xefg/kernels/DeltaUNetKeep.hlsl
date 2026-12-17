// Delta FG (build 33): DeltaUNetKeep.comp for the network port's D3D12 path (its DXIL kernels). The U-Net borrow's
// lender at full resolution: XeFG's U-Net output texture (W x H, 16 channels of bytes 0 .. 127 in 4 words) -> the
// port's tensor (a pixel at (y + 1) * dstWP + x + 1, 16 bytes each), which the later generated frames of the pair read
// (DeltaUNetBorrow.hlsl). Root signature of a U-Net conv writing XeFG's texture (root parameter N is binding N of the
// SPIR-V kernel, 2 .. 5 unused). Dispatch: (ceil(W / 8), ceil(H / 8), 1), a group of 64 covering an 8 x 8 tile.
// Compiled to DXIL with the Windows SDK's dxc by the workflow (xefg/kernels/build_unet_scale_dxil.py).

#define RS "RootConstants(num32BitConstants=12, b0), UAV(u1), SRV(t1), SRV(t2), SRV(t3), UAV(u0), DescriptorTable(UAV(u3))"

cbuffer Constants : register(b0) { uint W, H, dstWP; };

RWByteAddressBuffer Dst : register(u1);
RWTexture2D<uint4> Src : register(u3); // XeFG's own UAV

[RootSignature(RS)]
[numthreads(64, 1, 1)]
void main(uint3 group : SV_GroupID, uint index : SV_GroupIndex)
{
	const uint2 p = group.xy * 8u + uint2(index & 7u, index >> 3u);
	if (p.x >= W || p.y >= H)
		return;
	Dst.Store4(((p.y + 1u) * dstWP + p.x + 1u) * 16u, Src[p]);
}
