// Delta FG: depth and motion vectors an upscaler hands over (already at its render size) taken down to outSize, 80 % of
// that per axis (FrameGenerator::CaptureHalf). The same choice as upstream's HalfInputs.hlsl, for blocks that aren't
// 2 x 2: each output texel takes one pixel of its footprint in the source (1 or 2 pixels per axis at 80 %), with its
// motion vector, never a mix of two. A footprint with an edge in it gives its farthest pixel where a footprint around
// it is all in front (XeFG widens what is in front by itself), else its nearest, so that what is only a pixel or two
// wide stays. Compiled to DXIL with the Windows SDK's dxc by the workflow (shaders/DeltaScaledInputs.h).

#define RS "RootConstants(num32BitConstants=9, b0), DescriptorTable(SRV(t0, numDescriptors=2), UAV(u0, numDescriptors=2))"

cbuffer Constants : register(b0)
{
	uint2 depthBase;  // top left of the valid region in each source
	uint2 vectorBase;
	uint2 size;       // of that region, the same in both
	uint2 outSize;    // of the output, at most size and more than half of it per axis
	uint inverted;    // depth 1 is near
};

Texture2D<float> depths : register(t0);
Texture2D<float2> vectors : register(t1);
RWTexture2D<float> outDepths : register(u0);
RWTexture2D<float2> outVectors : register(u1);

// Pixel k of output texel block's footprint: its first and last column and row (the same where it's one wide)
uint2 Pixel(uint2 block, uint k)
{
	const uint2 first = block * size / outSize;
	const uint2 last = min(((block + 1) * size - 1) / outSize, size - 1);
	return uint2((k & 1) ? last.x : first.x, (k >> 1) ? last.y : first.y);
}

// Depth with smaller values nearer, whichever way the buffer goes
float Distance(uint2 pixel)
{
	const float depth = depths.Load(int3(pixel + depthBase, 0));
	return inverted ? -depth : depth;
}

[RootSignature(RS)]
[numthreads(8, 8, 1)]
void main(uint3 id : SV_DispatchThreadID)
{
	if (any(id.xy >= outSize))
		return;

	uint2 nearest = Pixel(id.xy, 0), farthest = nearest;
	float near = Distance(nearest), far = near;

	for (uint k = 1; k < 4; k++)
	{
		const uint2 p = Pixel(id.xy, k);
		const float d = Distance(p);

		if (d < near)
		{
			near = d;
			nearest = p;
		}

		if (d >= far)
		{
			far = d;
			farthest = p;
		}
	}

	uint2 pick = nearest;

	if (near != far)
	{
		const float middle = (near + far) * 0.5;

		for (uint n = 0; n < 9 && all(pick == nearest); n++)
		{
			const int2 block = int2(id.xy) + int2(n % 3, n / 3) - 1;

			if (n == 4 || block.x < 0 || block.y < 0 || uint(block.x) >= outSize.x || uint(block.y) >= outSize.y)
				continue;

			float blockFar = Distance(Pixel(uint2(block), 0));

			for (uint j = 1; j < 4; j++)
				blockFar = max(blockFar, Distance(Pixel(uint2(block), j)));

			if (blockFar < middle)
				pick = farthest;
		}
	}

	outDepths[id.xy] = depths.Load(int3(pick + depthBase, 0));
	outVectors[id.xy] = vectors.Load(int3(pick + vectorBase, 0));
}
