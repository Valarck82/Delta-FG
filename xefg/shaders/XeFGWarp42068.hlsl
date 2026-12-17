// XeFG 1.3.x shader 42068B (warp of both frames + U-Net input), from its DXIL by dxil-spirv and SPIRV-Cross.
// Same bindings as XeFG's. XEFG_NO_WARP_STORES leaves the 4 full resolution warps unwritten (measurement only)
static float _10263;

cbuffer _30_32 : register(b6, space0)
{
    float4 _32_m0[12] : packoffset(c0);
    float3 _32_last : packoffset(c12);
};

cbuffer _35_37 : register(b2, space0)
{
    float4 _37_m0[80] : packoffset(c0);
};

cbuffer _40_42 : register(b3, space0)
{
    float4 _42_m0[4] : packoffset(c0);
};

cbuffer _44_46 : register(b4, space0)
{
    float4 _46_m0[4] : packoffset(c0);
};

ByteAddressBuffer _8 : register(t0, space0);
ByteAddressBuffer _9 : register(t8, space0);
Texture2D<float4> _13 : register(t2, space0);
Texture2D<float4> _14 : register(t3, space0);
Texture2D<float4> _15 : register(t4, space0);
Texture2D<float4> _16 : register(t5, space0);
Texture2D<float4> _17 : register(t6, space0);
RWTexture2DArray<uint4> _20 : register(u0, space0);
RWTexture2D<float4> _23 : register(u1, space0);
RWTexture2D<float4> _24 : register(u2, space0);
RWTexture2D<float4> _25 : register(u3, space0);
RWTexture2D<float4> _26 : register(u4, space0);
SamplerState _49 : register(s0, space0);

static uint3 gl_WorkGroupID;
static uint3 gl_LocalInvocationID;
static uint3 gl_GlobalInvocationID;
struct SPIRV_Cross_Input
{
    uint3 gl_WorkGroupID : SV_GroupID;
    uint3 gl_LocalInvocationID : SV_GroupThreadID;
    uint3 gl_GlobalInvocationID : SV_DispatchThreadID;
};

uint spvPackHalf2x16(float2 value)
{
    uint2 Packed = f32tof16(value);
    return Packed.x | (Packed.y << 16);
}

float2 spvUnpackHalf2x16(uint value)
{
    return f16tof32(uint2(value & 0xffff, value >> 16));
}

uint spvBitfieldUExtract(uint Base, uint Offset, uint Count)
{
    uint Mask = Count == 32 ? 0xffffffff : ((1 << Count) - 1);
    return (Base >> Offset) & Mask;
}

uint2 spvBitfieldUExtract(uint2 Base, uint Offset, uint Count)
{
    uint Mask = Count == 32 ? 0xffffffff : ((1 << Count) - 1);
    return (Base >> Offset) & Mask;
}

uint3 spvBitfieldUExtract(uint3 Base, uint Offset, uint Count)
{
    uint Mask = Count == 32 ? 0xffffffff : ((1 << Count) - 1);
    return (Base >> Offset) & Mask;
}

uint4 spvBitfieldUExtract(uint4 Base, uint Offset, uint Count)
{
    uint Mask = Count == 32 ? 0xffffffff : ((1 << Count) - 1);
    return (Base >> Offset) & Mask;
}

int spvBitfieldSExtract(int Base, int Offset, int Count)
{
    int Mask = Count == 32 ? -1 : ((1 << Count) - 1);
    int Masked = (Base >> Offset) & Mask;
    int ExtendShift = (32 - Count) & 31;
    return (Masked << ExtendShift) >> ExtendShift;
}

int2 spvBitfieldSExtract(int2 Base, int Offset, int Count)
{
    int Mask = Count == 32 ? -1 : ((1 << Count) - 1);
    int2 Masked = (Base >> Offset) & Mask;
    int ExtendShift = (32 - Count) & 31;
    return (Masked << ExtendShift) >> ExtendShift;
}

int3 spvBitfieldSExtract(int3 Base, int Offset, int Count)
{
    int Mask = Count == 32 ? -1 : ((1 << Count) - 1);
    int3 Masked = (Base >> Offset) & Mask;
    int ExtendShift = (32 - Count) & 31;
    return (Masked << ExtendShift) >> ExtendShift;
}

int4 spvBitfieldSExtract(int4 Base, int Offset, int Count)
{
    int Mask = Count == 32 ? -1 : ((1 << Count) - 1);
    int4 Masked = (Base >> Offset) & Mask;
    int ExtendShift = (32 - Count) & 31;
    return (Masked << ExtendShift) >> ExtendShift;
}

uint ByteAddressMask(uint index, uint stride)
{
    return index & (4294967295u / stride);
}

void comp_main()
{
    uint4 _88 = asuint(_32_m0[7u]);
    uint _92 = _88.z;
    uint _97 = _88.w;
    if (((gl_GlobalInvocationID.x >= _88.x) && (gl_GlobalInvocationID.x < _92)) || ((gl_GlobalInvocationID.y >= _88.y) && (gl_GlobalInvocationID.y < _97)))
    {
        _20[uint3(gl_GlobalInvocationID.x, gl_GlobalInvocationID.y, 0u)] = uint4(0u, 0u, 0u, 0u);
    }
    else
    {
        if (!((gl_GlobalInvocationID.x >= _92) || (gl_GlobalInvocationID.y >= _97)))
        {
            uint _109 = (gl_LocalInvocationID.x + (gl_WorkGroupID.x << 3u)) << 1u;
            uint _110 = (gl_LocalInvocationID.y + (gl_WorkGroupID.y << 4u)) << 1u;
            float _111 = float(_109);
            float _112 = float(_110);
            uint4 _116 = asuint(_32_m0[9u]);
            uint _119 = _116.x + 4294967295u;
            uint _121 = _116.y + 4294967295u;
            float _130 = float(_119) / float(_116.z + 4294967295u);
            float _131 = float(_121) / float(_116.w + 4294967295u);
            float _132 = _130 * _111;
            float _133 = _131 * _112;
            float _135 = frac(_132);
            float _136 = frac(_133);
            uint _139 = uint(int(floor(_132)));
            uint _140 = uint(int(floor(_133)));
            uint _143 = min(max(_139, 0u), _119);
            uint4 _148 = asuint(_32_m0[11u]);
            uint _149 = _148.z;
            uint _150 = _149 * min(max(_140, 0u), _121);
            uint _151 = _150 + _143;
            uint _162 = ByteAddressMask(_151 * 2u, 4u);
            uint2 _169 = uint2(_8.Load((_162) * 4u), _8.Load((_162 + 1u) * 4u));
            uint _170 = _169.x;
            uint _171 = _169.y;
            float _184 = 1.0f - _135;
            float _186 = 1.0f - _136;
            float _187 = _186 * _184;
            uint _194 = min(max((_139 + 1u), 0u), _119);
            uint _195 = _150 + _194;
            uint _198 = ByteAddressMask(_195 * 2u, 4u);
            uint2 _204 = uint2(_8.Load((_198) * 4u), _8.Load((_198 + 1u) * 4u));
            uint _205 = _204.x;
            uint _206 = _204.y;
            float _217 = _186 * _135;
            uint _229 = _149 * min(max((_140 + 1u), 0u), _121);
            uint _230 = _229 + _143;
            uint _233 = ByteAddressMask(_230 * 2u, 4u);
            uint2 _239 = uint2(_8.Load((_233) * 4u), _8.Load((_233 + 1u) * 4u));
            uint _240 = _239.x;
            uint _241 = _239.y;
            float _252 = _184 * _136;
            uint _261 = _229 + _194;
            uint _264 = ByteAddressMask(_261 * 2u, 4u);
            uint2 _270 = uint2(_8.Load((_264) * 4u), _8.Load((_264 + 1u) * 4u));
            uint _271 = _270.x;
            uint _272 = _270.y;
            float _283 = _136 * _135;
            float _299 = _111 + 0.5f;
            float _301 = _112 + 0.5f;
            uint4 _306 = asuint(_32_m0[0u]);
            uint _307 = _306.x;
            uint _308 = _306.y;
            float _309 = float(_307);
            float _310 = float(_308);
            float _311 = ((_32_m0[11u].w * ((((spvUnpackHalf2x16(_205).x * _217) + (spvUnpackHalf2x16(_170).x * _187)) + (spvUnpackHalf2x16(_240).x * _252)) + (spvUnpackHalf2x16(_271).x * _283))) + _299) + _309;
            float _312 = ((_32_m0[11u].w * ((((spvUnpackHalf2x16(_205 >> 16u).x * _217) + (spvUnpackHalf2x16(_170 >> 16u).x * _187)) + (spvUnpackHalf2x16(_240 >> 16u).x * _252)) + (spvUnpackHalf2x16(_271 >> 16u).x * _283))) + _301) + _310;
            uint4 _317 = asuint(_32_m0[1u]);
            uint _318 = _317.x;
            uint _319 = _317.y;
            float _320 = float(_318);
            float _321 = float(_319);
            float _322 = ((_32_m0[11u].w * ((((spvUnpackHalf2x16(_206).x * _217) + (spvUnpackHalf2x16(_171).x * _187)) + (spvUnpackHalf2x16(_241).x * _252)) + (spvUnpackHalf2x16(_272).x * _283))) + _299) + _320;
            float _323 = ((_32_m0[11u].w * ((((spvUnpackHalf2x16(_206 >> 16u).x * _217) + (spvUnpackHalf2x16(_171 >> 16u).x * _187)) + (spvUnpackHalf2x16(_241 >> 16u).x * _252)) + (spvUnpackHalf2x16(_272 >> 16u).x * _283))) + _301) + _321;
            uint _326 = _306.z + _307;
            uint _327 = _306.w + _308;
            float _330 = float(_326) + (-0.50010001659393310546875f);
            float _332 = float(_327) + (-0.50010001659393310546875f);
            float _333 = _309 + 0.50010001659393310546875f;
            float _335 = _310 + 0.50010001659393310546875f;
            float _336 = isnan(_333) ? _311 : (isnan(_311) ? _333 : max(_311, _333));
            float _337 = isnan(_335) ? _312 : (isnan(_312) ? _335 : max(_312, _335));
            uint _349 = _317.z + _318;
            uint _350 = _317.w + _319;
            float _353 = float(_349) + (-0.50010001659393310546875f);
            float _354 = float(_350) + (-0.50010001659393310546875f);
            float _355 = _320 + 0.50010001659393310546875f;
            float _356 = _321 + 0.50010001659393310546875f;
            float _357 = isnan(_355) ? _322 : (isnan(_322) ? _355 : max(_322, _355));
            float _358 = isnan(_356) ? _323 : (isnan(_323) ? _356 : max(_323, _356));
            uint4 _372 = asuint(_32_m0[3u]);
            uint _373 = _372.x;
            uint _374 = _372.y;
            float _375 = float(_373);
            float _376 = float(_374);
            uint4 _384 = asuint(_32_m0[8u]);
            uint _385 = _384.z;
            uint _386 = _384.w;
            uint _397 = uint(int(floor(((_32_m0[2u].z * _299) * _375) + _32_m0[5u].z) + 0.5f));
            uint _398 = uint(int(floor(((_32_m0[2u].w * _301) * _376) + _32_m0[5u].w) + 0.5f));
            uint _399 = _397 + _385;
            uint _400 = _398 + _386;
            uint _405 = (_385 + 4294967295u) + _373;
            uint _407 = (_386 + 4294967295u) + _374;
            uint _412 = uint(min(int(uint(max(int(_399 + 4294967295u), int(_385)))), int(_405)));
            uint _413 = uint(min(int(uint(max(int(_400 + 4294967295u), int(_386)))), int(_407)));
            uint _419 = uint(min(int(uint(max(int(_399 + 1u), int(_385)))), int(_405)));
            uint _425 = uint(min(int(uint(max(int(_400 + 1u), int(_386)))), int(_407)));
            uint4 _436 = asuint(_32_m0[4u]);
            uint _437 = _436.x;
            uint _438 = _436.y;
            uint _439 = _437 + 4294967295u;
            uint _440 = _438 + 4294967295u;
            uint _443 = uint(min(int(uint(max(int(_397), int(0u)))), int(_439)));
            uint _445 = _437 * uint(min(int(uint(max(int(_398), int(0u)))), int(_440)));
            uint _446 = _445 + _443;
            uint4 _449 = uint4(_9.Load(ByteAddressMask(_446, 4u) * 4u), 0u, 0u, 0u);
            uint _450 = _449.x;
            float _459;
            if (_450 == 0u)
            {
                _459 = (-1000.0f) - _16.Load(int3(uint2(_399, _400), 0u)).x;
            }
            else
            {
                _459 = 1.0f - (float((_450 >> 16u) & 32767u) * 3.0518509447574615478515625e-05f);
            }
            uint _465 = uint(min(int(uint(max(int(_397 + 4294967295u), int(0u)))), int(_439)));
            uint _467 = _437 * uint(min(int(uint(max(int(_398 + 4294967295u), int(0u)))), int(_440)));
            uint _468 = _467 + _465;
            uint4 _471 = uint4(_9.Load(ByteAddressMask(_468, 4u) * 4u), 0u, 0u, 0u);
            uint _472 = _471.x;
            float _479;
            if (_472 == 0u)
            {
                _479 = (-1000.0f) - _16.Load(int3(uint2(_412, _413), 0u)).x;
            }
            else
            {
                _479 = 1.0f - (float((_472 >> 16u) & 32767u) * 3.0518509447574615478515625e-05f);
            }
            uint _483 = uint(min(int(uint(max(int(_397 + 1u), int(0u)))), int(_439)));
            uint _484 = _467 + _483;
            uint4 _487 = uint4(_9.Load(ByteAddressMask(_484, 4u) * 4u), 0u, 0u, 0u);
            uint _488 = _487.x;
            float _495;
            if (_488 == 0u)
            {
                _495 = (-1000.0f) - _16.Load(int3(uint2(_419, _413), 0u)).x;
            }
            else
            {
                _495 = 1.0f - (float((_488 >> 16u) & 32767u) * 3.0518509447574615478515625e-05f);
            }
            uint _500 = _437 * uint(min(int(uint(max(int(_398 + 1u), int(0u)))), int(_440)));
            uint _501 = _500 + _465;
            uint4 _504 = uint4(_9.Load(ByteAddressMask(_501, 4u) * 4u), 0u, 0u, 0u);
            uint _505 = _504.x;
            float _512;
            if (_505 == 0u)
            {
                _512 = (-1000.0f) - _16.Load(int3(uint2(_412, _425), 0u)).x;
            }
            else
            {
                _512 = 1.0f - (float((_505 >> 16u) & 32767u) * 3.0518509447574615478515625e-05f);
            }
            uint _514 = _500 + _483;
            uint4 _517 = uint4(_9.Load(ByteAddressMask(_514, 4u) * 4u), 0u, 0u, 0u);
            uint _518 = _517.x;
            float _525;
            if (_518 == 0u)
            {
                _525 = (-1000.0f) - _16.Load(int3(uint2(_419, _425), 0u)).x;
            }
            else
            {
                _525 = 1.0f - (float((_518 >> 16u) & 32767u) * 3.0518509447574615478515625e-05f);
            }
            float _528 = (-0.0f) - _479;
            float _529 = (-0.0f) - _495;
            float _530 = (-0.0f) - _512;
            float _531 = (-0.0f) - _525;
            uint _532 = _373 + 4294967295u;
            uint _533 = _374 + 4294967295u;
            float _538 = isnan(_529) ? _528 : (isnan(_528) ? _529 : max(_528, _529));
            float _539 = isnan(_531) ? _530 : (isnan(_530) ? _531 : max(_530, _531));
            bool _540 = _538 > _539;
            bool _544 = (isnan(_539) ? _538 : (isnan(_538) ? _539 : max(_538, _539))) > ((-0.0f) - _459);
            uint _551 = uint(min(int(uint(max(int((_544 ? (_540 ? ((_479 < _495) ? 4294967295u : 1u) : ((_512 < _525) ? 4294967295u : 1u)) : 0u) + _397), int(0u)))), int(_532)));
            uint _552 = uint(min(int(uint(max(int((_544 ? (_540 ? 4294967295u : 1u) : 0u) + _398), int(0u)))), int(_533)));
            uint _554 = (_437 * _552) + _551;
            uint4 _557 = uint4(_9.Load(ByteAddressMask(_554, 4u) * 4u), 0u, 0u, 0u);
            uint _558 = _557.x;
            bool _10254;
            float _10282;
            float _10284;
            float _10286;
            if (_558 == 0u)
            {
                _10282 = _10263;
                _10284 = _10263;
                _10286 = _10263;
                _10254 = true;
            }
            else
            {
                uint _561 = _554 + (_438 * _437);
                uint4 _564 = uint4(_9.Load(ByteAddressMask(_561, 4u) * 4u), 0u, 0u, 0u);
                uint _565 = _564.x;
                float2 _566 = spvUnpackHalf2x16(_558);
                float _567 = _566.x;
                float _571;
                if (_565 == 0u)
                {
                    _571 = 0.0f;
                }
                else
                {
                    _571 = spvUnpackHalf2x16(_565).x;
                }
                float _584 = abs(((_301 * 2.0f) * _32_m0[2u].w) + (-1.0f));
                float _588 = abs(((_299 * 2.0f) * _32_m0[2u].z) + (-1.0f));
                float _594 = (((isnan(_584) ? _588 : (isnan(_588) ? _584 : max(_588, _584))) + (-0.800000011920928955078125f)) * 5.000000476837158203125f) + 0.25f;
                float _10566 = isnan(0.0f) ? _594 : (isnan(_594) ? 0.0f : max(_594, 0.0f));
                float _597 = (isnan(1.0f) ? _10566 : (isnan(_10566) ? 1.0f : min(_10566, 1.0f))) * 0.099000036716461181640625f;
                float _611 = abs(((_32_m0[2u].w * 2.0f) * (_301 - (_32_m0[6u].w * _571))) + (-1.0f));
                float _615 = abs(((_32_m0[2u].z * 2.0f) * (_299 - (_32_m0[6u].z * _567))) + (-1.0f));
                float _622 = (((-0.89999997615814208984375f) - _597) + (isnan(_611) ? _615 : (isnan(_615) ? _611 : max(_615, _611)))) / (0.10000002384185791015625f - _597);
                float _10582 = isnan(0.0f) ? _622 : (isnan(_622) ? 0.0f : max(_622, 0.0f));
                float _10281;
                float _10283;
                float _10285;
                bool _10287;
                if (!((1.0f - (isnan(1.0f) ? _10582 : (isnan(_10582) ? 1.0f : min(_10582, 1.0f)))) >= _17.Load(int3(uint2(_109 & 30u, _110 & 30u), 0u)).x))
                {
                    _10281 = _10263;
                    _10283 = _10263;
                    _10285 = _10263;
                    _10287 = true;
                }
                else
                {
                    _10281 = _567;
                    _10283 = _571;
                    _10285 = 1.0f;
                    _10287 = false;
                }
                _10282 = _10281;
                _10284 = _10283;
                _10286 = _10285;
                _10254 = _10287;
            }
            float _646;
            float _647;
            float _648;
            if (_10254)
            {
                uint _626 = _384.x;
                uint _627 = _384.y;
                float4 _638 = _15.Load(int3(uint2(min(max((_626 + _551), _626), ((_626 + 4294967295u) + _373)), min(max((_627 + _552), _627), ((_627 + 4294967295u) + _374))), 0u));
                _646 = _32_m0[5u].x * _638.x;
                _647 = _32_m0[5u].y * _638.y;
                _648 = 0.0f;
            }
            else
            {
                _646 = _10282;
                _647 = _10284;
                _648 = _10286;
            }
            float _654 = float4(_32_last, 0.0f).z / (1.0f - float4(_32_last, 0.0f).z);
            uint4 _657 = asuint(_32_m0[2u]);
            uint _658 = _657.x;
            bool _659 = _109 >= _658;
            uint _660 = _657.y;
            bool _661 = _110 >= _660;
            bool _662 = _659 || _661;
            float _696;
            float _697;
            float _698;
            if (_662)
            {
                _696 = 0.0f;
                _697 = 0.0f;
                _698 = 0.0f;
            }
            else
            {
                float _673 = float(int(_326)) + (-0.50010001659393310546875f);
                float _674 = float(int(_327)) + (-0.50010001659393310546875f);
                float _675 = float(int(_307));
                float _676 = float(int(_308));
                float _677 = _675 + 0.50010001659393310546875f;
                float _678 = _676 + 0.50010001659393310546875f;
                float _680 = (_299 + _675) + ((_654 * _646) * _32_m0[6u].z);
                float _682 = (_301 + _676) + ((_654 * _647) * _32_m0[6u].w);
                float _683 = isnan(_677) ? _680 : (isnan(_680) ? _677 : max(_680, _677));
                float _684 = isnan(_678) ? _682 : (isnan(_682) ? _678 : max(_682, _678));
                float4 _691 = _13.SampleLevel(_49, float2((isnan(_673) ? _683 : (isnan(_683) ? _673 : min(_683, _673))) * _32_m0[10u].z, (isnan(_674) ? _684 : (isnan(_684) ? _674 : min(_684, _674))) * _32_m0[10u].w), 0.0f);
                _696 = _691.x;
                _697 = _691.y;
                _698 = _691.z;
            }
            uint _699 = _307 + _109;
            uint _700 = _308 + _110;
            float4 _701 = _13.Load(int3(uint2(_699, _700), 0u));
            float _703 = _701.x;
            float _704 = _701.y;
            float _705 = _701.z;
            float4 _707 = _13.SampleLevel(_49, float2(_32_m0[10u].z * (isnan(_330) ? _336 : (isnan(_336) ? _330 : min(_336, _330))), _32_m0[10u].w * (isnan(_332) ? _337 : (isnan(_337) ? _332 : min(_337, _332)))), 0.0f);
            float _709 = _707.x;
            float _710 = _707.y;
            float _711 = _707.z;
            float _10613 = isnan(0.0f) ? _709 : (isnan(_709) ? 0.0f : max(_709, 0.0f));
            float _712 = isnan(1.0f) ? _10613 : (isnan(_10613) ? 1.0f : min(_10613, 1.0f));
            float _10624 = isnan(0.0f) ? _710 : (isnan(_710) ? 0.0f : max(_710, 0.0f));
            float _713 = isnan(1.0f) ? _10624 : (isnan(_10624) ? 1.0f : min(_10624, 1.0f));
            float _10635 = isnan(0.0f) ? _711 : (isnan(_711) ? 0.0f : max(_711, 0.0f));
            float _714 = isnan(1.0f) ? _10635 : (isnan(_10635) ? 1.0f : min(_10635, 1.0f));
            float _745;
            float _746;
            float _747;
            if (_662)
            {
                _745 = 0.0f;
                _746 = 0.0f;
                _747 = 0.0f;
            }
            else
            {
                float _723 = float(int(_349)) + (-0.50010001659393310546875f);
                float _724 = float(int(_350)) + (-0.50010001659393310546875f);
                float _725 = float(int(_318));
                float _726 = float(int(_319));
                float _727 = _725 + 0.50010001659393310546875f;
                float _728 = _726 + 0.50010001659393310546875f;
                float _730 = (_299 + _725) - (_32_m0[6u].z * _646);
                float _732 = (_301 + _726) - (_32_m0[6u].w * _647);
                float _733 = isnan(_727) ? _730 : (isnan(_730) ? _727 : max(_730, _727));
                float _734 = isnan(_728) ? _732 : (isnan(_732) ? _728 : max(_732, _728));
                float4 _740 = _14.SampleLevel(_49, float2((isnan(_723) ? _733 : (isnan(_733) ? _723 : min(_733, _723))) * _32_m0[11u].x, (isnan(_724) ? _734 : (isnan(_734) ? _724 : min(_734, _724))) * _32_m0[11u].y), 0.0f);
                _745 = _740.x;
                _746 = _740.y;
                _747 = _740.z;
            }
            uint _748 = _318 + _109;
            uint _749 = _319 + _110;
            float4 _750 = _14.Load(int3(uint2(_748, _749), 0u));
            float _752 = _750.x;
            float _753 = _750.y;
            float _754 = _750.z;
            float4 _756 = _14.SampleLevel(_49, float2(_32_m0[11u].x * (isnan(_353) ? _357 : (isnan(_357) ? _353 : min(_357, _353))), _32_m0[11u].y * (isnan(_354) ? _358 : (isnan(_358) ? _354 : min(_358, _354)))), 0.0f);
            float _758 = _756.x;
            float _759 = _756.y;
            float _760 = _756.z;
            float _10666 = isnan(0.0f) ? _758 : (isnan(_758) ? 0.0f : max(_758, 0.0f));
            float _761 = isnan(1.0f) ? _10666 : (isnan(_10666) ? 1.0f : min(_10666, 1.0f));
            float _10677 = isnan(0.0f) ? _759 : (isnan(_759) ? 0.0f : max(_759, 0.0f));
            float _762 = isnan(1.0f) ? _10677 : (isnan(_10677) ? 1.0f : min(_10677, 1.0f));
            float _10688 = isnan(0.0f) ? _760 : (isnan(_760) ? 0.0f : max(_760, 0.0f));
            float _763 = isnan(1.0f) ? _10688 : (isnan(_10688) ? 1.0f : min(_10688, 1.0f));
            uint _764 = _109 | 1u;
            float _765 = float(_764);
            float _766 = _130 * _765;
            float _767 = frac(_766);
            uint _769 = uint(int(floor(_766)));
            uint _771 = min(max(_769, 0u), _119);
            uint _772 = _150 + _771;
            uint _775 = ByteAddressMask(_772 * 2u, 4u);
            uint2 _781 = uint2(_8.Load((_775) * 4u), _8.Load((_775 + 1u) * 4u));
            uint _782 = _781.x;
            uint _783 = _781.y;
            float _794 = 1.0f - _767;
            float _795 = _186 * _794;
            uint _802 = min(max((_769 + 1u), 0u), _119);
            uint _803 = _150 + _802;
            uint _806 = ByteAddressMask(_803 * 2u, 4u);
            uint2 _812 = uint2(_8.Load((_806) * 4u), _8.Load((_806 + 1u) * 4u));
            uint _813 = _812.x;
            uint _814 = _812.y;
            float _825 = _186 * _767;
            uint _834 = _229 + _771;
            uint _837 = ByteAddressMask(_834 * 2u, 4u);
            uint2 _843 = uint2(_8.Load((_837) * 4u), _8.Load((_837 + 1u) * 4u));
            uint _844 = _843.x;
            uint _845 = _843.y;
            float _856 = _794 * _136;
            uint _865 = _229 + _802;
            uint _868 = ByteAddressMask(_865 * 2u, 4u);
            uint2 _874 = uint2(_8.Load((_868) * 4u), _8.Load((_868 + 1u) * 4u));
            uint _875 = _874.x;
            uint _876 = _874.y;
            float _887 = _136 * _767;
            float _900 = _765 + 0.5f;
            float _903 = ((_32_m0[11u].w * ((((spvUnpackHalf2x16(_813).x * _825) + (spvUnpackHalf2x16(_782).x * _795)) + (spvUnpackHalf2x16(_844).x * _856)) + (spvUnpackHalf2x16(_875).x * _887))) + _900) + _309;
            float _904 = ((_32_m0[11u].w * ((((spvUnpackHalf2x16(_813 >> 16u).x * _825) + (spvUnpackHalf2x16(_782 >> 16u).x * _795)) + (spvUnpackHalf2x16(_844 >> 16u).x * _856)) + (spvUnpackHalf2x16(_875 >> 16u).x * _887))) + _301) + _310;
            float _907 = ((_32_m0[11u].w * ((((spvUnpackHalf2x16(_814).x * _825) + (spvUnpackHalf2x16(_783).x * _795)) + (spvUnpackHalf2x16(_845).x * _856)) + (spvUnpackHalf2x16(_876).x * _887))) + _900) + _320;
            float _908 = ((_32_m0[11u].w * ((((spvUnpackHalf2x16(_814 >> 16u).x * _825) + (spvUnpackHalf2x16(_783 >> 16u).x * _795)) + (spvUnpackHalf2x16(_845 >> 16u).x * _856)) + (spvUnpackHalf2x16(_876 >> 16u).x * _887))) + _301) + _321;
            float _909 = isnan(_333) ? _903 : (isnan(_903) ? _333 : max(_903, _333));
            float _910 = isnan(_335) ? _904 : (isnan(_904) ? _335 : max(_904, _335));
            float _915 = isnan(_355) ? _907 : (isnan(_907) ? _355 : max(_907, _355));
            float _916 = isnan(_356) ? _908 : (isnan(_908) ? _356 : max(_908, _356));
            uint _926 = uint(int(floor(((_32_m0[2u].z * _900) * _375) + _32_m0[5u].z) + 0.5f));
            uint _927 = _926 + _385;
            uint _933 = uint(min(int(uint(max(int(_927 + 4294967295u), int(_385)))), int(_405)));
            uint _939 = uint(min(int(uint(max(int(_927 + 1u), int(_385)))), int(_405)));
            uint _951 = uint(min(int(uint(max(int(_926), int(0u)))), int(_439)));
            uint _952 = _445 + _951;
            uint4 _955 = uint4(_9.Load(ByteAddressMask(_952, 4u) * 4u), 0u, 0u, 0u);
            uint _956 = _955.x;
            float _963;
            if (_956 == 0u)
            {
                _963 = (-1000.0f) - _16.Load(int3(uint2(_927, _400), 0u)).x;
            }
            else
            {
                _963 = 1.0f - (float((_956 >> 16u) & 32767u) * 3.0518509447574615478515625e-05f);
            }
            uint _967 = uint(min(int(uint(max(int(_926 + 4294967295u), int(0u)))), int(_439)));
            uint _968 = _467 + _967;
            uint4 _971 = uint4(_9.Load(ByteAddressMask(_968, 4u) * 4u), 0u, 0u, 0u);
            uint _972 = _971.x;
            float _979;
            if (_972 == 0u)
            {
                _979 = (-1000.0f) - _16.Load(int3(uint2(_933, _413), 0u)).x;
            }
            else
            {
                _979 = 1.0f - (float((_972 >> 16u) & 32767u) * 3.0518509447574615478515625e-05f);
            }
            uint _983 = uint(min(int(uint(max(int(_926 + 1u), int(0u)))), int(_439)));
            uint _984 = _467 + _983;
            uint4 _987 = uint4(_9.Load(ByteAddressMask(_984, 4u) * 4u), 0u, 0u, 0u);
            uint _988 = _987.x;
            float _995;
            if (_988 == 0u)
            {
                _995 = (-1000.0f) - _16.Load(int3(uint2(_939, _413), 0u)).x;
            }
            else
            {
                _995 = 1.0f - (float((_988 >> 16u) & 32767u) * 3.0518509447574615478515625e-05f);
            }
            uint _997 = _500 + _967;
            uint4 _1000 = uint4(_9.Load(ByteAddressMask(_997, 4u) * 4u), 0u, 0u, 0u);
            uint _1001 = _1000.x;
            float _1008;
            if (_1001 == 0u)
            {
                _1008 = (-1000.0f) - _16.Load(int3(uint2(_933, _425), 0u)).x;
            }
            else
            {
                _1008 = 1.0f - (float((_1001 >> 16u) & 32767u) * 3.0518509447574615478515625e-05f);
            }
            uint _1010 = _500 + _983;
            uint4 _1013 = uint4(_9.Load(ByteAddressMask(_1010, 4u) * 4u), 0u, 0u, 0u);
            uint _1014 = _1013.x;
            float _1021;
            if (_1014 == 0u)
            {
                _1021 = (-1000.0f) - _16.Load(int3(uint2(_939, _425), 0u)).x;
            }
            else
            {
                _1021 = 1.0f - (float((_1014 >> 16u) & 32767u) * 3.0518509447574615478515625e-05f);
            }
            float _1023 = (-0.0f) - _979;
            float _1024 = (-0.0f) - _995;
            float _1025 = (-0.0f) - _1008;
            float _1026 = (-0.0f) - _1021;
            float _1031 = isnan(_1024) ? _1023 : (isnan(_1023) ? _1024 : max(_1023, _1024));
            float _1032 = isnan(_1026) ? _1025 : (isnan(_1025) ? _1026 : max(_1025, _1026));
            bool _1033 = _1031 > _1032;
            bool _1037 = (isnan(_1032) ? _1031 : (isnan(_1031) ? _1032 : max(_1031, _1032))) > ((-0.0f) - _963);
            uint _1044 = uint(min(int(uint(max(int((_1037 ? (_1033 ? ((_979 < _995) ? 4294967295u : 1u) : ((_1008 < _1021) ? 4294967295u : 1u)) : 0u) + _926), int(0u)))), int(_532)));
            uint _1045 = uint(min(int(uint(max(int((_1037 ? (_1033 ? 4294967295u : 1u) : 0u) + _398), int(0u)))), int(_533)));
            uint _1047 = (_437 * _1045) + _1044;
            uint4 _1050 = uint4(_9.Load(ByteAddressMask(_1047, 4u) * 4u), 0u, 0u, 0u);
            uint _1051 = _1050.x;
            bool _10257;
            float _10276;
            float _10278;
            float _10280;
            if (_1051 == 0u)
            {
                _10276 = _10263;
                _10278 = _10263;
                _10280 = _10263;
                _10257 = true;
            }
            else
            {
                uint _1054 = _1047 + (_438 * _437);
                uint4 _1057 = uint4(_9.Load(ByteAddressMask(_1054, 4u) * 4u), 0u, 0u, 0u);
                uint _1058 = _1057.x;
                float2 _1059 = spvUnpackHalf2x16(_1051);
                float _1060 = _1059.x;
                float _1064;
                if (_1058 == 0u)
                {
                    _1064 = 0.0f;
                }
                else
                {
                    _1064 = spvUnpackHalf2x16(_1058).x;
                }
                float _1074 = abs(((_301 * 2.0f) * _32_m0[2u].w) + (-1.0f));
                float _1078 = abs(((_900 * 2.0f) * _32_m0[2u].z) + (-1.0f));
                float _1082 = (((isnan(_1074) ? _1078 : (isnan(_1078) ? _1074 : max(_1078, _1074))) + (-0.800000011920928955078125f)) * 5.000000476837158203125f) + 0.25f;
                float _10759 = isnan(0.0f) ? _1082 : (isnan(_1082) ? 0.0f : max(_1082, 0.0f));
                float _1084 = (isnan(1.0f) ? _10759 : (isnan(_10759) ? 1.0f : min(_10759, 1.0f))) * 0.099000036716461181640625f;
                float _1096 = abs(((_32_m0[2u].w * 2.0f) * (_301 - (_32_m0[6u].w * _1064))) + (-1.0f));
                float _1100 = abs(((_32_m0[2u].z * 2.0f) * (_900 - (_32_m0[6u].z * _1060))) + (-1.0f));
                float _1105 = (((-0.89999997615814208984375f) - _1084) + (isnan(_1096) ? _1100 : (isnan(_1100) ? _1096 : max(_1100, _1096)))) / (0.10000002384185791015625f - _1084);
                float _10775 = isnan(0.0f) ? _1105 : (isnan(_1105) ? 0.0f : max(_1105, 0.0f));
                float _10275;
                float _10277;
                float _10279;
                bool _10288;
                if (!((1.0f - (isnan(1.0f) ? _10775 : (isnan(_10775) ? 1.0f : min(_10775, 1.0f)))) >= _17.Load(int3(uint2(_764 & 31u, _110 & 30u), 0u)).x))
                {
                    _10275 = _10263;
                    _10277 = _10263;
                    _10279 = _10263;
                    _10288 = true;
                }
                else
                {
                    _10275 = _1060;
                    _10277 = _1064;
                    _10279 = 1.0f;
                    _10288 = false;
                }
                _10276 = _10275;
                _10278 = _10277;
                _10280 = _10279;
                _10257 = _10288;
            }
            float _1129;
            float _1130;
            float _1131;
            if (_10257)
            {
                uint _1109 = _384.x;
                uint _1110 = _384.y;
                float4 _1121 = _15.Load(int3(uint2(min(max((_1109 + _1044), _1109), ((_1109 + 4294967295u) + _373)), min(max((_1110 + _1045), _1110), ((_1110 + 4294967295u) + _374))), 0u));
                _1129 = _32_m0[5u].x * _1121.x;
                _1130 = _32_m0[5u].y * _1121.y;
                _1131 = 0.0f;
            }
            else
            {
                _1129 = _10276;
                _1130 = _10278;
                _1131 = _10280;
            }
            bool _1132 = _764 >= _658;
            bool _1133 = _1132 || _661;
            float _1166;
            float _1167;
            float _1168;
            if (_1133)
            {
                _1166 = 0.0f;
                _1167 = 0.0f;
                _1168 = 0.0f;
            }
            else
            {
                float _1144 = float(int(_326)) + (-0.50010001659393310546875f);
                float _1145 = float(int(_327)) + (-0.50010001659393310546875f);
                float _1146 = float(int(_307));
                float _1147 = float(int(_308));
                float _1148 = _1146 + 0.50010001659393310546875f;
                float _1149 = _1147 + 0.50010001659393310546875f;
                float _1151 = (_900 + _1146) + ((_654 * _1129) * _32_m0[6u].z);
                float _1153 = (_301 + _1147) + ((_654 * _1130) * _32_m0[6u].w);
                float _1154 = isnan(_1148) ? _1151 : (isnan(_1151) ? _1148 : max(_1151, _1148));
                float _1155 = isnan(_1149) ? _1153 : (isnan(_1153) ? _1149 : max(_1153, _1149));
                float4 _1161 = _13.SampleLevel(_49, float2((isnan(_1144) ? _1154 : (isnan(_1154) ? _1144 : min(_1154, _1144))) * _32_m0[10u].z, (isnan(_1145) ? _1155 : (isnan(_1155) ? _1145 : min(_1155, _1145))) * _32_m0[10u].w), 0.0f);
                _1166 = _1161.x;
                _1167 = _1161.y;
                _1168 = _1161.z;
            }
            uint _1169 = _307 + _764;
            float4 _1170 = _13.Load(int3(uint2(_1169, _700), 0u));
            float _1172 = _1170.x;
            float _1173 = _1170.y;
            float _1174 = _1170.z;
            float4 _1176 = _13.SampleLevel(_49, float2(_32_m0[10u].z * (isnan(_330) ? _909 : (isnan(_909) ? _330 : min(_909, _330))), _32_m0[10u].w * (isnan(_332) ? _910 : (isnan(_910) ? _332 : min(_910, _332)))), 0.0f);
            float _1178 = _1176.x;
            float _1179 = _1176.y;
            float _1180 = _1176.z;
            float _10806 = isnan(0.0f) ? _1178 : (isnan(_1178) ? 0.0f : max(_1178, 0.0f));
            float _1181 = isnan(1.0f) ? _10806 : (isnan(_10806) ? 1.0f : min(_10806, 1.0f));
            float _10817 = isnan(0.0f) ? _1179 : (isnan(_1179) ? 0.0f : max(_1179, 0.0f));
            float _1182 = isnan(1.0f) ? _10817 : (isnan(_10817) ? 1.0f : min(_10817, 1.0f));
            float _10828 = isnan(0.0f) ? _1180 : (isnan(_1180) ? 0.0f : max(_1180, 0.0f));
            float _1183 = isnan(1.0f) ? _10828 : (isnan(_10828) ? 1.0f : min(_10828, 1.0f));
            float _1214;
            float _1215;
            float _1216;
            if (_1133)
            {
                _1214 = 0.0f;
                _1215 = 0.0f;
                _1216 = 0.0f;
            }
            else
            {
                float _1192 = float(int(_349)) + (-0.50010001659393310546875f);
                float _1193 = float(int(_350)) + (-0.50010001659393310546875f);
                float _1194 = float(int(_318));
                float _1195 = float(int(_319));
                float _1196 = _1194 + 0.50010001659393310546875f;
                float _1197 = _1195 + 0.50010001659393310546875f;
                float _1199 = (_900 + _1194) - (_32_m0[6u].z * _1129);
                float _1201 = (_301 + _1195) - (_32_m0[6u].w * _1130);
                float _1202 = isnan(_1196) ? _1199 : (isnan(_1199) ? _1196 : max(_1199, _1196));
                float _1203 = isnan(_1197) ? _1201 : (isnan(_1201) ? _1197 : max(_1201, _1197));
                float4 _1209 = _14.SampleLevel(_49, float2((isnan(_1192) ? _1202 : (isnan(_1202) ? _1192 : min(_1202, _1192))) * _32_m0[11u].x, (isnan(_1193) ? _1203 : (isnan(_1203) ? _1193 : min(_1203, _1193))) * _32_m0[11u].y), 0.0f);
                _1214 = _1209.x;
                _1215 = _1209.y;
                _1216 = _1209.z;
            }
            uint _1217 = _318 + _764;
            float4 _1218 = _14.Load(int3(uint2(_1217, _749), 0u));
            float _1220 = _1218.x;
            float _1221 = _1218.y;
            float _1222 = _1218.z;
            float4 _1224 = _14.SampleLevel(_49, float2(_32_m0[11u].x * (isnan(_353) ? _915 : (isnan(_915) ? _353 : min(_915, _353))), _32_m0[11u].y * (isnan(_354) ? _916 : (isnan(_916) ? _354 : min(_916, _354)))), 0.0f);
            float _1226 = _1224.x;
            float _1227 = _1224.y;
            float _1228 = _1224.z;
            float _10859 = isnan(0.0f) ? _1226 : (isnan(_1226) ? 0.0f : max(_1226, 0.0f));
            float _1229 = isnan(1.0f) ? _10859 : (isnan(_10859) ? 1.0f : min(_10859, 1.0f));
            float _10870 = isnan(0.0f) ? _1227 : (isnan(_1227) ? 0.0f : max(_1227, 0.0f));
            float _1230 = isnan(1.0f) ? _10870 : (isnan(_10870) ? 1.0f : min(_10870, 1.0f));
            float _10881 = isnan(0.0f) ? _1228 : (isnan(_1228) ? 0.0f : max(_1228, 0.0f));
            float _1231 = isnan(1.0f) ? _10881 : (isnan(_10881) ? 1.0f : min(_10881, 1.0f));
            uint _1232 = _110 | 1u;
            float _1233 = float(_1232);
            float _1234 = _131 * _1233;
            float _1235 = frac(_1234);
            uint _1237 = uint(int(floor(_1234)));
            uint _1240 = _149 * min(max(_1237, 0u), _121);
            uint _1241 = _1240 + _143;
            uint _1244 = ByteAddressMask(_1241 * 2u, 4u);
            uint2 _1250 = uint2(_8.Load((_1244) * 4u), _8.Load((_1244 + 1u) * 4u));
            uint _1251 = _1250.x;
            uint _1252 = _1250.y;
            float _1263 = 1.0f - _1235;
            float _1264 = _1263 * _184;
            uint _1269 = _1240 + _194;
            uint _1272 = ByteAddressMask(_1269 * 2u, 4u);
            uint2 _1278 = uint2(_8.Load((_1272) * 4u), _8.Load((_1272 + 1u) * 4u));
            uint _1279 = _1278.x;
            uint _1280 = _1278.y;
            float _1291 = _1263 * _135;
            uint _1303 = _149 * min(max((_1237 + 1u), 0u), _121);
            uint _1304 = _1303 + _143;
            uint _1307 = ByteAddressMask(_1304 * 2u, 4u);
            uint2 _1313 = uint2(_8.Load((_1307) * 4u), _8.Load((_1307 + 1u) * 4u));
            uint _1314 = _1313.x;
            uint _1315 = _1313.y;
            float _1326 = _184 * _1235;
            uint _1335 = _1303 + _194;
            uint _1338 = ByteAddressMask(_1335 * 2u, 4u);
            uint2 _1344 = uint2(_8.Load((_1338) * 4u), _8.Load((_1338 + 1u) * 4u));
            uint _1345 = _1344.x;
            uint _1346 = _1344.y;
            float _1357 = _1235 * _135;
            float _1370 = _1233 + 0.5f;
            float _1373 = ((_32_m0[11u].w * ((((spvUnpackHalf2x16(_1279).x * _1291) + (spvUnpackHalf2x16(_1251).x * _1264)) + (spvUnpackHalf2x16(_1314).x * _1326)) + (spvUnpackHalf2x16(_1345).x * _1357))) + _299) + _309;
            float _1374 = ((_32_m0[11u].w * ((((spvUnpackHalf2x16(_1279 >> 16u).x * _1291) + (spvUnpackHalf2x16(_1251 >> 16u).x * _1264)) + (spvUnpackHalf2x16(_1314 >> 16u).x * _1326)) + (spvUnpackHalf2x16(_1345 >> 16u).x * _1357))) + _1370) + _310;
            float _1377 = ((_32_m0[11u].w * ((((spvUnpackHalf2x16(_1280).x * _1291) + (spvUnpackHalf2x16(_1252).x * _1264)) + (spvUnpackHalf2x16(_1315).x * _1326)) + (spvUnpackHalf2x16(_1346).x * _1357))) + _299) + _320;
            float _1378 = ((_32_m0[11u].w * ((((spvUnpackHalf2x16(_1280 >> 16u).x * _1291) + (spvUnpackHalf2x16(_1252 >> 16u).x * _1264)) + (spvUnpackHalf2x16(_1315 >> 16u).x * _1326)) + (spvUnpackHalf2x16(_1346 >> 16u).x * _1357))) + _1370) + _321;
            float _1379 = isnan(_333) ? _1373 : (isnan(_1373) ? _333 : max(_1373, _333));
            float _1380 = isnan(_335) ? _1374 : (isnan(_1374) ? _335 : max(_1374, _335));
            float _1385 = isnan(_355) ? _1377 : (isnan(_1377) ? _355 : max(_1377, _355));
            float _1386 = isnan(_356) ? _1378 : (isnan(_1378) ? _356 : max(_1378, _356));
            uint _1396 = uint(int(floor(((_32_m0[2u].w * _1370) * _376) + _32_m0[5u].w) + 0.5f));
            uint _1397 = _1396 + _386;
            uint _1403 = uint(min(int(uint(max(int(_1397 + 4294967295u), int(_386)))), int(_407)));
            uint _1412 = uint(min(int(uint(max(int(_1397 + 1u), int(_386)))), int(_407)));
            uint _1422 = _437 * uint(min(int(uint(max(int(_1396), int(0u)))), int(_440)));
            uint _1423 = _1422 + _443;
            uint4 _1426 = uint4(_9.Load(ByteAddressMask(_1423, 4u) * 4u), 0u, 0u, 0u);
            uint _1427 = _1426.x;
            float _1434;
            if (_1427 == 0u)
            {
                _1434 = (-1000.0f) - _16.Load(int3(uint2(_399, _1397), 0u)).x;
            }
            else
            {
                _1434 = 1.0f - (float((_1427 >> 16u) & 32767u) * 3.0518509447574615478515625e-05f);
            }
            uint _1439 = _437 * uint(min(int(uint(max(int(_1396 + 4294967295u), int(0u)))), int(_440)));
            uint _1440 = _1439 + _465;
            uint4 _1443 = uint4(_9.Load(ByteAddressMask(_1440, 4u) * 4u), 0u, 0u, 0u);
            uint _1444 = _1443.x;
            float _1451;
            if (_1444 == 0u)
            {
                _1451 = (-1000.0f) - _16.Load(int3(uint2(_412, _1403), 0u)).x;
            }
            else
            {
                _1451 = 1.0f - (float((_1444 >> 16u) & 32767u) * 3.0518509447574615478515625e-05f);
            }
            uint _1453 = _1439 + _483;
            uint4 _1456 = uint4(_9.Load(ByteAddressMask(_1453, 4u) * 4u), 0u, 0u, 0u);
            uint _1457 = _1456.x;
            float _1464;
            if (_1457 == 0u)
            {
                _1464 = (-1000.0f) - _16.Load(int3(uint2(_419, _1403), 0u)).x;
            }
            else
            {
                _1464 = 1.0f - (float((_1457 >> 16u) & 32767u) * 3.0518509447574615478515625e-05f);
            }
            uint _1469 = _437 * uint(min(int(uint(max(int(_1396 + 1u), int(0u)))), int(_440)));
            uint _1470 = _1469 + _465;
            uint4 _1473 = uint4(_9.Load(ByteAddressMask(_1470, 4u) * 4u), 0u, 0u, 0u);
            uint _1474 = _1473.x;
            float _1481;
            if (_1474 == 0u)
            {
                _1481 = (-1000.0f) - _16.Load(int3(uint2(_412, _1412), 0u)).x;
            }
            else
            {
                _1481 = 1.0f - (float((_1474 >> 16u) & 32767u) * 3.0518509447574615478515625e-05f);
            }
            uint _1483 = _1469 + _483;
            uint4 _1486 = uint4(_9.Load(ByteAddressMask(_1483, 4u) * 4u), 0u, 0u, 0u);
            uint _1487 = _1486.x;
            float _1494;
            if (_1487 == 0u)
            {
                _1494 = (-1000.0f) - _16.Load(int3(uint2(_419, _1412), 0u)).x;
            }
            else
            {
                _1494 = 1.0f - (float((_1487 >> 16u) & 32767u) * 3.0518509447574615478515625e-05f);
            }
            float _1496 = (-0.0f) - _1451;
            float _1497 = (-0.0f) - _1464;
            float _1498 = (-0.0f) - _1481;
            float _1499 = (-0.0f) - _1494;
            float _1504 = isnan(_1497) ? _1496 : (isnan(_1496) ? _1497 : max(_1496, _1497));
            float _1505 = isnan(_1499) ? _1498 : (isnan(_1498) ? _1499 : max(_1498, _1499));
            bool _1506 = _1504 > _1505;
            bool _1510 = (isnan(_1505) ? _1504 : (isnan(_1504) ? _1505 : max(_1504, _1505))) > ((-0.0f) - _1434);
            uint _1517 = uint(min(int(uint(max(int((_1510 ? (_1506 ? ((_1451 < _1464) ? 4294967295u : 1u) : ((_1481 < _1494) ? 4294967295u : 1u)) : 0u) + _397), int(0u)))), int(_532)));
            uint _1518 = uint(min(int(uint(max(int((_1510 ? (_1506 ? 4294967295u : 1u) : 0u) + _1396), int(0u)))), int(_533)));
            uint _1520 = (_437 * _1518) + _1517;
            uint4 _1523 = uint4(_9.Load(ByteAddressMask(_1520, 4u) * 4u), 0u, 0u, 0u);
            uint _1524 = _1523.x;
            bool _10259;
            float _10270;
            float _10272;
            float _10274;
            if (_1524 == 0u)
            {
                _10270 = _10263;
                _10272 = _10263;
                _10274 = _10263;
                _10259 = true;
            }
            else
            {
                uint _1527 = _1520 + (_438 * _437);
                uint4 _1530 = uint4(_9.Load(ByteAddressMask(_1527, 4u) * 4u), 0u, 0u, 0u);
                uint _1531 = _1530.x;
                float2 _1532 = spvUnpackHalf2x16(_1524);
                float _1533 = _1532.x;
                float _1537;
                if (_1531 == 0u)
                {
                    _1537 = 0.0f;
                }
                else
                {
                    _1537 = spvUnpackHalf2x16(_1531).x;
                }
                float _1546 = abs(((_1370 * 2.0f) * _32_m0[2u].w) + (-1.0f));
                float _1550 = abs(((_299 * 2.0f) * _32_m0[2u].z) + (-1.0f));
                float _1554 = (((isnan(_1546) ? _1550 : (isnan(_1550) ? _1546 : max(_1550, _1546))) + (-0.800000011920928955078125f)) * 5.000000476837158203125f) + 0.25f;
                float _10952 = isnan(0.0f) ? _1554 : (isnan(_1554) ? 0.0f : max(_1554, 0.0f));
                float _1556 = (isnan(1.0f) ? _10952 : (isnan(_10952) ? 1.0f : min(_10952, 1.0f))) * 0.099000036716461181640625f;
                float _1568 = abs(((_32_m0[2u].w * 2.0f) * (_1370 - (_32_m0[6u].w * _1537))) + (-1.0f));
                float _1572 = abs(((_32_m0[2u].z * 2.0f) * (_299 - (_32_m0[6u].z * _1533))) + (-1.0f));
                float _1577 = (((-0.89999997615814208984375f) - _1556) + (isnan(_1568) ? _1572 : (isnan(_1572) ? _1568 : max(_1572, _1568)))) / (0.10000002384185791015625f - _1556);
                float _10968 = isnan(0.0f) ? _1577 : (isnan(_1577) ? 0.0f : max(_1577, 0.0f));
                float _10269;
                float _10271;
                float _10273;
                bool _10289;
                if (!((1.0f - (isnan(1.0f) ? _10968 : (isnan(_10968) ? 1.0f : min(_10968, 1.0f)))) >= _17.Load(int3(uint2(_109 & 30u, _1232 & 31u), 0u)).x))
                {
                    _10269 = _10263;
                    _10271 = _10263;
                    _10273 = _10263;
                    _10289 = true;
                }
                else
                {
                    _10269 = _1533;
                    _10271 = _1537;
                    _10273 = 1.0f;
                    _10289 = false;
                }
                _10270 = _10269;
                _10272 = _10271;
                _10274 = _10273;
                _10259 = _10289;
            }
            float _1601;
            float _1602;
            float _1603;
            if (_10259)
            {
                uint _1581 = _384.x;
                uint _1582 = _384.y;
                float4 _1593 = _15.Load(int3(uint2(min(max((_1581 + _1517), _1581), ((_1581 + 4294967295u) + _373)), min(max((_1582 + _1518), _1582), ((_1582 + 4294967295u) + _374))), 0u));
                _1601 = _32_m0[5u].x * _1593.x;
                _1602 = _32_m0[5u].y * _1593.y;
                _1603 = 0.0f;
            }
            else
            {
                _1601 = _10270;
                _1602 = _10272;
                _1603 = _10274;
            }
            bool _1604 = _1232 >= _660;
            bool _1605 = _659 || _1604;
            float _1638;
            float _1639;
            float _1640;
            if (_1605)
            {
                _1638 = 0.0f;
                _1639 = 0.0f;
                _1640 = 0.0f;
            }
            else
            {
                float _1616 = float(int(_326)) + (-0.50010001659393310546875f);
                float _1617 = float(int(_327)) + (-0.50010001659393310546875f);
                float _1618 = float(int(_307));
                float _1619 = float(int(_308));
                float _1620 = _1618 + 0.50010001659393310546875f;
                float _1621 = _1619 + 0.50010001659393310546875f;
                float _1623 = (_299 + _1618) + ((_654 * _1601) * _32_m0[6u].z);
                float _1625 = (_1370 + _1619) + ((_654 * _1602) * _32_m0[6u].w);
                float _1626 = isnan(_1620) ? _1623 : (isnan(_1623) ? _1620 : max(_1623, _1620));
                float _1627 = isnan(_1621) ? _1625 : (isnan(_1625) ? _1621 : max(_1625, _1621));
                float4 _1633 = _13.SampleLevel(_49, float2((isnan(_1616) ? _1626 : (isnan(_1626) ? _1616 : min(_1626, _1616))) * _32_m0[10u].z, (isnan(_1617) ? _1627 : (isnan(_1627) ? _1617 : min(_1627, _1617))) * _32_m0[10u].w), 0.0f);
                _1638 = _1633.x;
                _1639 = _1633.y;
                _1640 = _1633.z;
            }
            uint _1641 = _308 + _1232;
            float4 _1642 = _13.Load(int3(uint2(_699, _1641), 0u));
            float _1644 = _1642.x;
            float _1645 = _1642.y;
            float _1646 = _1642.z;
            float4 _1648 = _13.SampleLevel(_49, float2(_32_m0[10u].z * (isnan(_330) ? _1379 : (isnan(_1379) ? _330 : min(_1379, _330))), _32_m0[10u].w * (isnan(_332) ? _1380 : (isnan(_1380) ? _332 : min(_1380, _332)))), 0.0f);
            float _1650 = _1648.x;
            float _1651 = _1648.y;
            float _1652 = _1648.z;
            float _10999 = isnan(0.0f) ? _1650 : (isnan(_1650) ? 0.0f : max(_1650, 0.0f));
            float _1653 = isnan(1.0f) ? _10999 : (isnan(_10999) ? 1.0f : min(_10999, 1.0f));
            float _11010 = isnan(0.0f) ? _1651 : (isnan(_1651) ? 0.0f : max(_1651, 0.0f));
            float _1654 = isnan(1.0f) ? _11010 : (isnan(_11010) ? 1.0f : min(_11010, 1.0f));
            float _11021 = isnan(0.0f) ? _1652 : (isnan(_1652) ? 0.0f : max(_1652, 0.0f));
            float _1655 = isnan(1.0f) ? _11021 : (isnan(_11021) ? 1.0f : min(_11021, 1.0f));
            float _1686;
            float _1687;
            float _1688;
            if (_1605)
            {
                _1686 = 0.0f;
                _1687 = 0.0f;
                _1688 = 0.0f;
            }
            else
            {
                float _1664 = float(int(_349)) + (-0.50010001659393310546875f);
                float _1665 = float(int(_350)) + (-0.50010001659393310546875f);
                float _1666 = float(int(_318));
                float _1667 = float(int(_319));
                float _1668 = _1666 + 0.50010001659393310546875f;
                float _1669 = _1667 + 0.50010001659393310546875f;
                float _1671 = (_299 + _1666) - (_32_m0[6u].z * _1601);
                float _1673 = (_1370 + _1667) - (_32_m0[6u].w * _1602);
                float _1674 = isnan(_1668) ? _1671 : (isnan(_1671) ? _1668 : max(_1671, _1668));
                float _1675 = isnan(_1669) ? _1673 : (isnan(_1673) ? _1669 : max(_1673, _1669));
                float4 _1681 = _14.SampleLevel(_49, float2((isnan(_1664) ? _1674 : (isnan(_1674) ? _1664 : min(_1674, _1664))) * _32_m0[11u].x, (isnan(_1665) ? _1675 : (isnan(_1675) ? _1665 : min(_1675, _1665))) * _32_m0[11u].y), 0.0f);
                _1686 = _1681.x;
                _1687 = _1681.y;
                _1688 = _1681.z;
            }
            uint _1689 = _319 + _1232;
            float4 _1690 = _14.Load(int3(uint2(_748, _1689), 0u));
            float _1692 = _1690.x;
            float _1693 = _1690.y;
            float _1694 = _1690.z;
            float4 _1696 = _14.SampleLevel(_49, float2(_32_m0[11u].x * (isnan(_353) ? _1385 : (isnan(_1385) ? _353 : min(_1385, _353))), _32_m0[11u].y * (isnan(_354) ? _1386 : (isnan(_1386) ? _354 : min(_1386, _354)))), 0.0f);
            float _1698 = _1696.x;
            float _1699 = _1696.y;
            float _1700 = _1696.z;
            float _11052 = isnan(0.0f) ? _1698 : (isnan(_1698) ? 0.0f : max(_1698, 0.0f));
            float _1701 = isnan(1.0f) ? _11052 : (isnan(_11052) ? 1.0f : min(_11052, 1.0f));
            float _11063 = isnan(0.0f) ? _1699 : (isnan(_1699) ? 0.0f : max(_1699, 0.0f));
            float _1702 = isnan(1.0f) ? _11063 : (isnan(_11063) ? 1.0f : min(_11063, 1.0f));
            float _11074 = isnan(0.0f) ? _1700 : (isnan(_1700) ? 0.0f : max(_1700, 0.0f));
            float _1703 = isnan(1.0f) ? _11074 : (isnan(_11074) ? 1.0f : min(_11074, 1.0f));
            uint _1704 = _1240 + _771;
            uint _1707 = ByteAddressMask(_1704 * 2u, 4u);
            uint2 _1713 = uint2(_8.Load((_1707) * 4u), _8.Load((_1707 + 1u) * 4u));
            uint _1714 = _1713.x;
            uint _1715 = _1713.y;
            float _1726 = _1263 * _794;
            uint _1731 = _1240 + _802;
            uint _1734 = ByteAddressMask(_1731 * 2u, 4u);
            uint2 _1740 = uint2(_8.Load((_1734) * 4u), _8.Load((_1734 + 1u) * 4u));
            uint _1741 = _1740.x;
            uint _1742 = _1740.y;
            float _1753 = _1263 * _767;
            uint _1762 = _1303 + _771;
            uint _1765 = ByteAddressMask(_1762 * 2u, 4u);
            uint2 _1771 = uint2(_8.Load((_1765) * 4u), _8.Load((_1765 + 1u) * 4u));
            uint _1772 = _1771.x;
            uint _1773 = _1771.y;
            float _1784 = _794 * _1235;
            uint _1793 = _1303 + _802;
            uint _1796 = ByteAddressMask(_1793 * 2u, 4u);
            uint2 _1802 = uint2(_8.Load((_1796) * 4u), _8.Load((_1796 + 1u) * 4u));
            uint _1803 = _1802.x;
            uint _1804 = _1802.y;
            float _1815 = _1235 * _767;
            float _1830 = ((_32_m0[11u].w * ((((spvUnpackHalf2x16(_1741).x * _1753) + (spvUnpackHalf2x16(_1714).x * _1726)) + (spvUnpackHalf2x16(_1772).x * _1784)) + (spvUnpackHalf2x16(_1803).x * _1815))) + _900) + _309;
            float _1831 = ((_32_m0[11u].w * ((((spvUnpackHalf2x16(_1741 >> 16u).x * _1753) + (spvUnpackHalf2x16(_1714 >> 16u).x * _1726)) + (spvUnpackHalf2x16(_1772 >> 16u).x * _1784)) + (spvUnpackHalf2x16(_1803 >> 16u).x * _1815))) + _1370) + _310;
            float _1834 = ((_32_m0[11u].w * ((((spvUnpackHalf2x16(_1742).x * _1753) + (spvUnpackHalf2x16(_1715).x * _1726)) + (spvUnpackHalf2x16(_1773).x * _1784)) + (spvUnpackHalf2x16(_1804).x * _1815))) + _900) + _320;
            float _1835 = ((_32_m0[11u].w * ((((spvUnpackHalf2x16(_1742 >> 16u).x * _1753) + (spvUnpackHalf2x16(_1715 >> 16u).x * _1726)) + (spvUnpackHalf2x16(_1773 >> 16u).x * _1784)) + (spvUnpackHalf2x16(_1804 >> 16u).x * _1815))) + _1370) + _321;
            float _1836 = isnan(_333) ? _1830 : (isnan(_1830) ? _333 : max(_1830, _333));
            float _1837 = isnan(_335) ? _1831 : (isnan(_1831) ? _335 : max(_1831, _335));
            float _1842 = isnan(_355) ? _1834 : (isnan(_1834) ? _355 : max(_1834, _355));
            float _1843 = isnan(_356) ? _1835 : (isnan(_1835) ? _356 : max(_1835, _356));
            uint _1864 = _1422 + _951;
            uint4 _1867 = uint4(_9.Load(ByteAddressMask(_1864, 4u) * 4u), 0u, 0u, 0u);
            uint _1868 = _1867.x;
            float _1875;
            if (_1868 == 0u)
            {
                _1875 = (-1000.0f) - _16.Load(int3(uint2(_927, _1397), 0u)).x;
            }
            else
            {
                _1875 = 1.0f - (float((_1868 >> 16u) & 32767u) * 3.0518509447574615478515625e-05f);
            }
            uint _1877 = _1439 + _967;
            uint4 _1880 = uint4(_9.Load(ByteAddressMask(_1877, 4u) * 4u), 0u, 0u, 0u);
            uint _1881 = _1880.x;
            float _1888;
            if (_1881 == 0u)
            {
                _1888 = (-1000.0f) - _16.Load(int3(uint2(_933, _1403), 0u)).x;
            }
            else
            {
                _1888 = 1.0f - (float((_1881 >> 16u) & 32767u) * 3.0518509447574615478515625e-05f);
            }
            uint _1890 = _1439 + _983;
            uint4 _1893 = uint4(_9.Load(ByteAddressMask(_1890, 4u) * 4u), 0u, 0u, 0u);
            uint _1894 = _1893.x;
            float _1901;
            if (_1894 == 0u)
            {
                _1901 = (-1000.0f) - _16.Load(int3(uint2(_939, _1403), 0u)).x;
            }
            else
            {
                _1901 = 1.0f - (float((_1894 >> 16u) & 32767u) * 3.0518509447574615478515625e-05f);
            }
            uint _1903 = _1469 + _967;
            uint4 _1906 = uint4(_9.Load(ByteAddressMask(_1903, 4u) * 4u), 0u, 0u, 0u);
            uint _1907 = _1906.x;
            float _1914;
            if (_1907 == 0u)
            {
                _1914 = (-1000.0f) - _16.Load(int3(uint2(_933, _1412), 0u)).x;
            }
            else
            {
                _1914 = 1.0f - (float((_1907 >> 16u) & 32767u) * 3.0518509447574615478515625e-05f);
            }
            uint _1916 = _1469 + _983;
            uint4 _1919 = uint4(_9.Load(ByteAddressMask(_1916, 4u) * 4u), 0u, 0u, 0u);
            uint _1920 = _1919.x;
            float _1927;
            if (_1920 == 0u)
            {
                _1927 = (-1000.0f) - _16.Load(int3(uint2(_939, _1412), 0u)).x;
            }
            else
            {
                _1927 = 1.0f - (float((_1920 >> 16u) & 32767u) * 3.0518509447574615478515625e-05f);
            }
            float _1929 = (-0.0f) - _1888;
            float _1930 = (-0.0f) - _1901;
            float _1931 = (-0.0f) - _1914;
            float _1932 = (-0.0f) - _1927;
            float _1937 = isnan(_1930) ? _1929 : (isnan(_1929) ? _1930 : max(_1929, _1930));
            float _1938 = isnan(_1932) ? _1931 : (isnan(_1931) ? _1932 : max(_1931, _1932));
            bool _1939 = _1937 > _1938;
            bool _1943 = (isnan(_1938) ? _1937 : (isnan(_1937) ? _1938 : max(_1937, _1938))) > ((-0.0f) - _1875);
            uint _1950 = uint(min(int(uint(max(int((_1943 ? (_1939 ? ((_1888 < _1901) ? 4294967295u : 1u) : ((_1914 < _1927) ? 4294967295u : 1u)) : 0u) + _926), int(0u)))), int(_532)));
            uint _1951 = uint(min(int(uint(max(int((_1943 ? (_1939 ? 4294967295u : 1u) : 0u) + _1396), int(0u)))), int(_533)));
            uint _1953 = (_437 * _1951) + _1950;
            uint4 _1956 = uint4(_9.Load(ByteAddressMask(_1953, 4u) * 4u), 0u, 0u, 0u);
            uint _1957 = _1956.x;
            bool _10261;
            float _10264;
            float _10266;
            float _10268;
            if (_1957 == 0u)
            {
                _10264 = _10263;
                _10266 = _10263;
                _10268 = _10263;
                _10261 = true;
            }
            else
            {
                uint _1960 = _1953 + (_438 * _437);
                uint4 _1963 = uint4(_9.Load(ByteAddressMask(_1960, 4u) * 4u), 0u, 0u, 0u);
                uint _1964 = _1963.x;
                float2 _1965 = spvUnpackHalf2x16(_1957);
                float _1966 = _1965.x;
                float _1970;
                if (_1964 == 0u)
                {
                    _1970 = 0.0f;
                }
                else
                {
                    _1970 = spvUnpackHalf2x16(_1964).x;
                }
                float _1979 = abs(((_1370 * 2.0f) * _32_m0[2u].w) + (-1.0f));
                float _1983 = abs(((_900 * 2.0f) * _32_m0[2u].z) + (-1.0f));
                float _1987 = (((isnan(_1979) ? _1983 : (isnan(_1983) ? _1979 : max(_1983, _1979))) + (-0.800000011920928955078125f)) * 5.000000476837158203125f) + 0.25f;
                float _11145 = isnan(0.0f) ? _1987 : (isnan(_1987) ? 0.0f : max(_1987, 0.0f));
                float _1989 = (isnan(1.0f) ? _11145 : (isnan(_11145) ? 1.0f : min(_11145, 1.0f))) * 0.099000036716461181640625f;
                float _2001 = abs(((_32_m0[2u].w * 2.0f) * (_1370 - (_32_m0[6u].w * _1970))) + (-1.0f));
                float _2005 = abs(((_32_m0[2u].z * 2.0f) * (_900 - (_32_m0[6u].z * _1966))) + (-1.0f));
                float _2010 = (((-0.89999997615814208984375f) - _1989) + (isnan(_2001) ? _2005 : (isnan(_2005) ? _2001 : max(_2005, _2001)))) / (0.10000002384185791015625f - _1989);
                float _11161 = isnan(0.0f) ? _2010 : (isnan(_2010) ? 0.0f : max(_2010, 0.0f));
                float _10262;
                float _10265;
                float _10267;
                bool _10290;
                if (!((1.0f - (isnan(1.0f) ? _11161 : (isnan(_11161) ? 1.0f : min(_11161, 1.0f)))) >= _17.Load(int3(uint2(_764 & 31u, _1232 & 31u), 0u)).x))
                {
                    _10262 = _10263;
                    _10265 = _10263;
                    _10267 = _10263;
                    _10290 = true;
                }
                else
                {
                    _10262 = _1966;
                    _10265 = _1970;
                    _10267 = 1.0f;
                    _10290 = false;
                }
                _10264 = _10262;
                _10266 = _10265;
                _10268 = _10267;
                _10261 = _10290;
            }
            float _2034;
            float _2035;
            float _2036;
            if (_10261)
            {
                uint _2014 = _384.x;
                uint _2015 = _384.y;
                float4 _2026 = _15.Load(int3(uint2(min(max((_2014 + _1950), _2014), ((_2014 + 4294967295u) + _373)), min(max((_2015 + _1951), _2015), ((_2015 + 4294967295u) + _374))), 0u));
                _2034 = _32_m0[5u].x * _2026.x;
                _2035 = _32_m0[5u].y * _2026.y;
                _2036 = 0.0f;
            }
            else
            {
                _2034 = _10264;
                _2035 = _10266;
                _2036 = _10268;
            }
            bool _2037 = _1132 || _1604;
            float _2070;
            float _2071;
            float _2072;
            if (_2037)
            {
                _2070 = 0.0f;
                _2071 = 0.0f;
                _2072 = 0.0f;
            }
            else
            {
                float _2048 = float(int(_326)) + (-0.50010001659393310546875f);
                float _2049 = float(int(_327)) + (-0.50010001659393310546875f);
                float _2050 = float(int(_307));
                float _2051 = float(int(_308));
                float _2052 = _2050 + 0.50010001659393310546875f;
                float _2053 = _2051 + 0.50010001659393310546875f;
                float _2055 = (_900 + _2050) + ((_654 * _2034) * _32_m0[6u].z);
                float _2057 = (_1370 + _2051) + ((_654 * _2035) * _32_m0[6u].w);
                float _2058 = isnan(_2052) ? _2055 : (isnan(_2055) ? _2052 : max(_2055, _2052));
                float _2059 = isnan(_2053) ? _2057 : (isnan(_2057) ? _2053 : max(_2057, _2053));
                float4 _2065 = _13.SampleLevel(_49, float2((isnan(_2048) ? _2058 : (isnan(_2058) ? _2048 : min(_2058, _2048))) * _32_m0[10u].z, (isnan(_2049) ? _2059 : (isnan(_2059) ? _2049 : min(_2059, _2049))) * _32_m0[10u].w), 0.0f);
                _2070 = _2065.x;
                _2071 = _2065.y;
                _2072 = _2065.z;
            }
            float4 _2073 = _13.Load(int3(uint2(_1169, _1641), 0u));
            float _2075 = _2073.x;
            float _2076 = _2073.y;
            float _2077 = _2073.z;
            float4 _2079 = _13.SampleLevel(_49, float2(_32_m0[10u].z * (isnan(_330) ? _1836 : (isnan(_1836) ? _330 : min(_1836, _330))), _32_m0[10u].w * (isnan(_332) ? _1837 : (isnan(_1837) ? _332 : min(_1837, _332)))), 0.0f);
            float _2081 = _2079.x;
            float _2082 = _2079.y;
            float _2083 = _2079.z;
            float _11192 = isnan(0.0f) ? _2081 : (isnan(_2081) ? 0.0f : max(_2081, 0.0f));
            float _2084 = isnan(1.0f) ? _11192 : (isnan(_11192) ? 1.0f : min(_11192, 1.0f));
            float _11203 = isnan(0.0f) ? _2082 : (isnan(_2082) ? 0.0f : max(_2082, 0.0f));
            float _2085 = isnan(1.0f) ? _11203 : (isnan(_11203) ? 1.0f : min(_11203, 1.0f));
            float _11214 = isnan(0.0f) ? _2083 : (isnan(_2083) ? 0.0f : max(_2083, 0.0f));
            float _2086 = isnan(1.0f) ? _11214 : (isnan(_11214) ? 1.0f : min(_11214, 1.0f));
            float _2117;
            float _2118;
            float _2119;
            if (_2037)
            {
                _2117 = 0.0f;
                _2118 = 0.0f;
                _2119 = 0.0f;
            }
            else
            {
                float _2095 = float(int(_349)) + (-0.50010001659393310546875f);
                float _2096 = float(int(_350)) + (-0.50010001659393310546875f);
                float _2097 = float(int(_318));
                float _2098 = float(int(_319));
                float _2099 = _2097 + 0.50010001659393310546875f;
                float _2100 = _2098 + 0.50010001659393310546875f;
                float _2102 = (_900 + _2097) - (_32_m0[6u].z * _2034);
                float _2104 = (_1370 + _2098) - (_32_m0[6u].w * _2035);
                float _2105 = isnan(_2099) ? _2102 : (isnan(_2102) ? _2099 : max(_2102, _2099));
                float _2106 = isnan(_2100) ? _2104 : (isnan(_2104) ? _2100 : max(_2104, _2100));
                float4 _2112 = _14.SampleLevel(_49, float2((isnan(_2095) ? _2105 : (isnan(_2105) ? _2095 : min(_2105, _2095))) * _32_m0[11u].x, (isnan(_2096) ? _2106 : (isnan(_2106) ? _2096 : min(_2106, _2096))) * _32_m0[11u].y), 0.0f);
                _2117 = _2112.x;
                _2118 = _2112.y;
                _2119 = _2112.z;
            }
            float4 _2120 = _14.Load(int3(uint2(_1217, _1689), 0u));
            float _2122 = _2120.x;
            float _2123 = _2120.y;
            float _2124 = _2120.z;
            float4 _2126 = _14.SampleLevel(_49, float2(_32_m0[11u].x * (isnan(_353) ? _1842 : (isnan(_1842) ? _353 : min(_1842, _353))), _32_m0[11u].y * (isnan(_354) ? _1843 : (isnan(_1843) ? _354 : min(_1843, _354)))), 0.0f);
            float _2128 = _2126.x;
            float _2129 = _2126.y;
            float _2130 = _2126.z;
            float _11245 = isnan(0.0f) ? _2128 : (isnan(_2128) ? 0.0f : max(_2128, 0.0f));
            float _2131 = isnan(1.0f) ? _11245 : (isnan(_11245) ? 1.0f : min(_11245, 1.0f));
            float _11256 = isnan(0.0f) ? _2129 : (isnan(_2129) ? 0.0f : max(_2129, 0.0f));
            float _2132 = isnan(1.0f) ? _11256 : (isnan(_11256) ? 1.0f : min(_11256, 1.0f));
            float _11267 = isnan(0.0f) ? _2130 : (isnan(_2130) ? 0.0f : max(_2130, 0.0f));
            float _2133 = isnan(1.0f) ? _11267 : (isnan(_11267) ? 1.0f : min(_11267, 1.0f));
#ifndef XEFG_NO_WARP_STORES
            _23[uint2(_109, _110)] = float4(_712, _713, _714, 0.0f);
#endif
#ifndef XEFG_NO_WARP_STORES
            _24[uint2(_109, _110)] = float4(_761, _762, _763, 0.0f);
#endif
#ifndef XEFG_NO_WARP_STORES
            _25[uint2(_109, _110)] = float4(_696, _697, _698, 0.0f);
#endif
#ifndef XEFG_NO_WARP_STORES
            _26[uint2(_109, _110)] = float4(_745, _746, _747, 0.0f);
#endif
#ifndef XEFG_NO_WARP_STORES
            _23[uint2(_764, _110)] = float4(_1181, _1182, _1183, 0.0f);
#endif
#ifndef XEFG_NO_WARP_STORES
            _24[uint2(_764, _110)] = float4(_1229, _1230, _1231, 0.0f);
#endif
#ifndef XEFG_NO_WARP_STORES
            _25[uint2(_764, _110)] = float4(_1166, _1167, _1168, 0.0f);
#endif
#ifndef XEFG_NO_WARP_STORES
            _26[uint2(_764, _110)] = float4(_1214, _1215, _1216, 0.0f);
#endif
#ifndef XEFG_NO_WARP_STORES
            _23[uint2(_109, _1232)] = float4(_1653, _1654, _1655, 0.0f);
#endif
#ifndef XEFG_NO_WARP_STORES
            _24[uint2(_109, _1232)] = float4(_1701, _1702, _1703, 0.0f);
#endif
#ifndef XEFG_NO_WARP_STORES
            _25[uint2(_109, _1232)] = float4(_1638, _1639, _1640, 0.0f);
#endif
#ifndef XEFG_NO_WARP_STORES
            _26[uint2(_109, _1232)] = float4(_1686, _1687, _1688, 0.0f);
#endif
#ifndef XEFG_NO_WARP_STORES
            _23[uint2(_764, _1232)] = float4(_2084, _2085, _2086, 0.0f);
#endif
#ifndef XEFG_NO_WARP_STORES
            _24[uint2(_764, _1232)] = float4(_2131, _2132, _2133, 0.0f);
#endif
#ifndef XEFG_NO_WARP_STORES
            _25[uint2(_764, _1232)] = float4(_2070, _2071, _2072, 0.0f);
#endif
#ifndef XEFG_NO_WARP_STORES
            _26[uint2(_764, _1232)] = float4(_2117, _2118, _2119, 0.0f);
#endif
            bool _2170 = asuint(float4(_32_last, 0.0f)).x == 1u;
            float _2216;
            float _2217;
            float _2218;
            if (_2170)
            {
                float _2178 = exp2(log2(_696) * 0.0126833133399486541748046875f);
                float _2179 = exp2(log2(_697) * 0.0126833133399486541748046875f);
                float _2180 = exp2(log2(_698) * 0.0126833133399486541748046875f);
                float _2181 = _2178 + (-0.8359375f);
                float _2183 = _2179 + (-0.8359375f);
                float _2184 = _2180 + (-0.8359375f);
                float _2209 = exp2(log2((isnan(0.0f) ? _2181 : (isnan(_2181) ? 0.0f : max(_2181, 0.0f))) / (18.8515625f - (_2178 * 18.6875f))) * 2.8533611297607421875f) * 4.589730739593505859375f;
                float _2211 = exp2(log2((isnan(0.0f) ? _2183 : (isnan(_2183) ? 0.0f : max(_2183, 0.0f))) / (18.8515625f - (_2179 * 18.6875f))) * 2.8533611297607421875f) * 4.589730739593505859375f;
                float _2212 = exp2(log2((isnan(0.0f) ? _2184 : (isnan(_2184) ? 0.0f : max(_2184, 0.0f))) / (18.8515625f - (_2180 * 18.6875f))) * 2.8533611297607421875f) * 4.589730739593505859375f;
                _2216 = isnan(1.0f) ? _2209 : (isnan(_2209) ? 1.0f : min(_2209, 1.0f));
                _2217 = isnan(1.0f) ? _2211 : (isnan(_2211) ? 1.0f : min(_2211, 1.0f));
                _2218 = isnan(1.0f) ? _2212 : (isnan(_2212) ? 1.0f : min(_2212, 1.0f));
            }
            else
            {
                _2216 = _696;
                _2217 = _697;
                _2218 = _698;
            }
            float _2258;
            float _2259;
            float _2260;
            if (_2170)
            {
                float _2225 = exp2(log2(_745) * 0.0126833133399486541748046875f);
                float _2226 = exp2(log2(_746) * 0.0126833133399486541748046875f);
                float _2227 = exp2(log2(_747) * 0.0126833133399486541748046875f);
                float _2228 = _2225 + (-0.8359375f);
                float _2229 = _2226 + (-0.8359375f);
                float _2230 = _2227 + (-0.8359375f);
                float _2252 = exp2(log2((isnan(0.0f) ? _2228 : (isnan(_2228) ? 0.0f : max(_2228, 0.0f))) / (18.8515625f - (_2225 * 18.6875f))) * 2.8533611297607421875f) * 4.589730739593505859375f;
                float _2253 = exp2(log2((isnan(0.0f) ? _2229 : (isnan(_2229) ? 0.0f : max(_2229, 0.0f))) / (18.8515625f - (_2226 * 18.6875f))) * 2.8533611297607421875f) * 4.589730739593505859375f;
                float _2254 = exp2(log2((isnan(0.0f) ? _2230 : (isnan(_2230) ? 0.0f : max(_2230, 0.0f))) / (18.8515625f - (_2227 * 18.6875f))) * 2.8533611297607421875f) * 4.589730739593505859375f;
                _2258 = isnan(1.0f) ? _2252 : (isnan(_2252) ? 1.0f : min(_2252, 1.0f));
                _2259 = isnan(1.0f) ? _2253 : (isnan(_2253) ? 1.0f : min(_2253, 1.0f));
                _2260 = isnan(1.0f) ? _2254 : (isnan(_2254) ? 1.0f : min(_2254, 1.0f));
            }
            else
            {
                _2258 = _745;
                _2259 = _746;
                _2260 = _747;
            }
            float _2300;
            float _2301;
            float _2302;
            if (_2170)
            {
                float _2267 = exp2(log2(_712) * 0.0126833133399486541748046875f);
                float _2268 = exp2(log2(_713) * 0.0126833133399486541748046875f);
                float _2269 = exp2(log2(_714) * 0.0126833133399486541748046875f);
                float _2270 = _2267 + (-0.8359375f);
                float _2271 = _2268 + (-0.8359375f);
                float _2272 = _2269 + (-0.8359375f);
                float _2294 = exp2(log2((isnan(0.0f) ? _2270 : (isnan(_2270) ? 0.0f : max(_2270, 0.0f))) / (18.8515625f - (_2267 * 18.6875f))) * 2.8533611297607421875f) * 4.589730739593505859375f;
                float _2295 = exp2(log2((isnan(0.0f) ? _2271 : (isnan(_2271) ? 0.0f : max(_2271, 0.0f))) / (18.8515625f - (_2268 * 18.6875f))) * 2.8533611297607421875f) * 4.589730739593505859375f;
                float _2296 = exp2(log2((isnan(0.0f) ? _2272 : (isnan(_2272) ? 0.0f : max(_2272, 0.0f))) / (18.8515625f - (_2269 * 18.6875f))) * 2.8533611297607421875f) * 4.589730739593505859375f;
                _2300 = isnan(1.0f) ? _2294 : (isnan(_2294) ? 1.0f : min(_2294, 1.0f));
                _2301 = isnan(1.0f) ? _2295 : (isnan(_2295) ? 1.0f : min(_2295, 1.0f));
                _2302 = isnan(1.0f) ? _2296 : (isnan(_2296) ? 1.0f : min(_2296, 1.0f));
            }
            else
            {
                _2300 = _712;
                _2301 = _713;
                _2302 = _714;
            }
            float _2342;
            float _2343;
            float _2344;
            if (_2170)
            {
                float _2309 = exp2(log2(_761) * 0.0126833133399486541748046875f);
                float _2310 = exp2(log2(_762) * 0.0126833133399486541748046875f);
                float _2311 = exp2(log2(_763) * 0.0126833133399486541748046875f);
                float _2312 = _2309 + (-0.8359375f);
                float _2313 = _2310 + (-0.8359375f);
                float _2314 = _2311 + (-0.8359375f);
                float _2336 = exp2(log2((isnan(0.0f) ? _2312 : (isnan(_2312) ? 0.0f : max(_2312, 0.0f))) / (18.8515625f - (_2309 * 18.6875f))) * 2.8533611297607421875f) * 4.589730739593505859375f;
                float _2337 = exp2(log2((isnan(0.0f) ? _2313 : (isnan(_2313) ? 0.0f : max(_2313, 0.0f))) / (18.8515625f - (_2310 * 18.6875f))) * 2.8533611297607421875f) * 4.589730739593505859375f;
                float _2338 = exp2(log2((isnan(0.0f) ? _2314 : (isnan(_2314) ? 0.0f : max(_2314, 0.0f))) / (18.8515625f - (_2311 * 18.6875f))) * 2.8533611297607421875f) * 4.589730739593505859375f;
                _2342 = isnan(1.0f) ? _2336 : (isnan(_2336) ? 1.0f : min(_2336, 1.0f));
                _2343 = isnan(1.0f) ? _2337 : (isnan(_2337) ? 1.0f : min(_2337, 1.0f));
                _2344 = isnan(1.0f) ? _2338 : (isnan(_2338) ? 1.0f : min(_2338, 1.0f));
            }
            else
            {
                _2342 = _761;
                _2343 = _762;
                _2344 = _763;
            }
            float _2384;
            float _2385;
            float _2386;
            if (_2170)
            {
                float _2351 = exp2(log2(_703) * 0.0126833133399486541748046875f);
                float _2352 = exp2(log2(_704) * 0.0126833133399486541748046875f);
                float _2353 = exp2(log2(_705) * 0.0126833133399486541748046875f);
                float _2354 = _2351 + (-0.8359375f);
                float _2355 = _2352 + (-0.8359375f);
                float _2356 = _2353 + (-0.8359375f);
                float _2378 = exp2(log2((isnan(0.0f) ? _2354 : (isnan(_2354) ? 0.0f : max(_2354, 0.0f))) / (18.8515625f - (_2351 * 18.6875f))) * 2.8533611297607421875f) * 4.589730739593505859375f;
                float _2379 = exp2(log2((isnan(0.0f) ? _2355 : (isnan(_2355) ? 0.0f : max(_2355, 0.0f))) / (18.8515625f - (_2352 * 18.6875f))) * 2.8533611297607421875f) * 4.589730739593505859375f;
                float _2380 = exp2(log2((isnan(0.0f) ? _2356 : (isnan(_2356) ? 0.0f : max(_2356, 0.0f))) / (18.8515625f - (_2353 * 18.6875f))) * 2.8533611297607421875f) * 4.589730739593505859375f;
                _2384 = isnan(1.0f) ? _2378 : (isnan(_2378) ? 1.0f : min(_2378, 1.0f));
                _2385 = isnan(1.0f) ? _2379 : (isnan(_2379) ? 1.0f : min(_2379, 1.0f));
                _2386 = isnan(1.0f) ? _2380 : (isnan(_2380) ? 1.0f : min(_2380, 1.0f));
            }
            else
            {
                _2384 = _703;
                _2385 = _704;
                _2386 = _705;
            }
            float _2426;
            float _2427;
            float _2428;
            if (_2170)
            {
                float _2393 = exp2(log2(_752) * 0.0126833133399486541748046875f);
                float _2394 = exp2(log2(_753) * 0.0126833133399486541748046875f);
                float _2395 = exp2(log2(_754) * 0.0126833133399486541748046875f);
                float _2396 = _2393 + (-0.8359375f);
                float _2397 = _2394 + (-0.8359375f);
                float _2398 = _2395 + (-0.8359375f);
                float _2420 = exp2(log2((isnan(0.0f) ? _2396 : (isnan(_2396) ? 0.0f : max(_2396, 0.0f))) / (18.8515625f - (_2393 * 18.6875f))) * 2.8533611297607421875f) * 4.589730739593505859375f;
                float _2421 = exp2(log2((isnan(0.0f) ? _2397 : (isnan(_2397) ? 0.0f : max(_2397, 0.0f))) / (18.8515625f - (_2394 * 18.6875f))) * 2.8533611297607421875f) * 4.589730739593505859375f;
                float _2422 = exp2(log2((isnan(0.0f) ? _2398 : (isnan(_2398) ? 0.0f : max(_2398, 0.0f))) / (18.8515625f - (_2395 * 18.6875f))) * 2.8533611297607421875f) * 4.589730739593505859375f;
                _2426 = isnan(1.0f) ? _2420 : (isnan(_2420) ? 1.0f : min(_2420, 1.0f));
                _2427 = isnan(1.0f) ? _2421 : (isnan(_2421) ? 1.0f : min(_2421, 1.0f));
                _2428 = isnan(1.0f) ? _2422 : (isnan(_2422) ? 1.0f : min(_2422, 1.0f));
            }
            else
            {
                _2426 = _752;
                _2427 = _753;
                _2428 = _754;
            }
            float _2429 = isnan(0.0f) ? _2216 : (isnan(_2216) ? 0.0f : max(_2216, 0.0f));
            float _2430 = isnan(0.0f) ? _2217 : (isnan(_2217) ? 0.0f : max(_2217, 0.0f));
            float _2431 = isnan(0.0f) ? _2218 : (isnan(_2218) ? 0.0f : max(_2218, 0.0f));
            float _2432 = isnan(0.0f) ? _2258 : (isnan(_2258) ? 0.0f : max(_2258, 0.0f));
            uint _2455 = uint(min(int(uint(max(int(uint(int((isnan(1.0f) ? _2429 : (isnan(_2429) ? 1.0f : min(_2429, 1.0f))) * 255.0f)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _2457 = uint(min(int(uint(max(int(uint(int((isnan(1.0f) ? _2430 : (isnan(_2430) ? 1.0f : min(_2430, 1.0f))) * 255.0f)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _2458 = uint(min(int(uint(max(int(uint(int((isnan(1.0f) ? _2431 : (isnan(_2431) ? 1.0f : min(_2431, 1.0f))) * 255.0f)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _2459 = uint(min(int(uint(max(int(uint(int((isnan(1.0f) ? _2432 : (isnan(_2432) ? 1.0f : min(_2432, 1.0f))) * 255.0f)) + 4294967168u), int(4294967168u)))), int(127u)));
            float _2460 = isnan(0.0f) ? _2259 : (isnan(_2259) ? 0.0f : max(_2259, 0.0f));
            float _2461 = isnan(0.0f) ? _2260 : (isnan(_2260) ? 0.0f : max(_2260, 0.0f));
            float _2462 = isnan(0.0f) ? _2300 : (isnan(_2300) ? 0.0f : max(_2300, 0.0f));
            float _2463 = isnan(0.0f) ? _2301 : (isnan(_2301) ? 0.0f : max(_2301, 0.0f));
            uint _2484 = uint(min(int(uint(max(int(uint(int((isnan(1.0f) ? _2460 : (isnan(_2460) ? 1.0f : min(_2460, 1.0f))) * 255.0f)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _2485 = uint(min(int(uint(max(int(uint(int((isnan(1.0f) ? _2461 : (isnan(_2461) ? 1.0f : min(_2461, 1.0f))) * 255.0f)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _2486 = uint(min(int(uint(max(int(uint(int((isnan(1.0f) ? _2462 : (isnan(_2462) ? 1.0f : min(_2462, 1.0f))) * 255.0f)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _2487 = uint(min(int(uint(max(int(uint(int((isnan(1.0f) ? _2463 : (isnan(_2463) ? 1.0f : min(_2463, 1.0f))) * 255.0f)) + 4294967168u), int(4294967168u)))), int(127u)));
            float _2488 = isnan(0.0f) ? _2302 : (isnan(_2302) ? 0.0f : max(_2302, 0.0f));
            float _2489 = isnan(0.0f) ? _2342 : (isnan(_2342) ? 0.0f : max(_2342, 0.0f));
            float _2490 = isnan(0.0f) ? _2343 : (isnan(_2343) ? 0.0f : max(_2343, 0.0f));
            float _2491 = isnan(0.0f) ? _2344 : (isnan(_2344) ? 0.0f : max(_2344, 0.0f));
            uint _2512 = uint(min(int(uint(max(int(uint(int((isnan(1.0f) ? _2488 : (isnan(_2488) ? 1.0f : min(_2488, 1.0f))) * 255.0f)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _2513 = uint(min(int(uint(max(int(uint(int((isnan(1.0f) ? _2489 : (isnan(_2489) ? 1.0f : min(_2489, 1.0f))) * 255.0f)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _2514 = uint(min(int(uint(max(int(uint(int((isnan(1.0f) ? _2490 : (isnan(_2490) ? 1.0f : min(_2490, 1.0f))) * 255.0f)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _2515 = uint(min(int(uint(max(int(uint(int((isnan(1.0f) ? _2491 : (isnan(_2491) ? 1.0f : min(_2491, 1.0f))) * 255.0f)) + 4294967168u), int(4294967168u)))), int(127u)));
            float _2516 = isnan(0.0f) ? _648 : (isnan(_648) ? 0.0f : max(_648, 0.0f));
            float _2517 = isnan(0.0f) ? _2384 : (isnan(_2384) ? 0.0f : max(_2384, 0.0f));
            float _2518 = isnan(0.0f) ? _2385 : (isnan(_2385) ? 0.0f : max(_2385, 0.0f));
            float _2519 = isnan(0.0f) ? _2386 : (isnan(_2386) ? 0.0f : max(_2386, 0.0f));
            uint _2540 = uint(min(int(uint(max(int(uint(int((isnan(1.0f) ? _2516 : (isnan(_2516) ? 1.0f : min(_2516, 1.0f))) * 255.0f)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _2541 = uint(min(int(uint(max(int(uint(int((isnan(1.0f) ? _2517 : (isnan(_2517) ? 1.0f : min(_2517, 1.0f))) * 255.0f)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _2542 = uint(min(int(uint(max(int(uint(int((isnan(1.0f) ? _2518 : (isnan(_2518) ? 1.0f : min(_2518, 1.0f))) * 255.0f)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _2543 = uint(min(int(uint(max(int(uint(int((isnan(1.0f) ? _2519 : (isnan(_2519) ? 1.0f : min(_2519, 1.0f))) * 255.0f)) + 4294967168u), int(4294967168u)))), int(127u)));
            float _2544 = isnan(0.0f) ? _2426 : (isnan(_2426) ? 0.0f : max(_2426, 0.0f));
            float _2545 = isnan(0.0f) ? _2427 : (isnan(_2427) ? 0.0f : max(_2427, 0.0f));
            float _2546 = isnan(0.0f) ? _2428 : (isnan(_2428) ? 0.0f : max(_2428, 0.0f));
            uint _2562 = uint(min(int(uint(max(int(uint(int((isnan(1.0f) ? _2544 : (isnan(_2544) ? 1.0f : min(_2544, 1.0f))) * 255.0f)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _2563 = uint(min(int(uint(max(int(uint(int((isnan(1.0f) ? _2545 : (isnan(_2545) ? 1.0f : min(_2545, 1.0f))) * 255.0f)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _2564 = uint(min(int(uint(max(int(uint(int((isnan(1.0f) ? _2546 : (isnan(_2546) ? 1.0f : min(_2546, 1.0f))) * 255.0f)) + 4294967168u), int(4294967168u)))), int(127u)));
            float _2680;
            float _2681;
            float _2682;
            if (_2170)
            {
                float _2647 = exp2(log2(_1166) * 0.0126833133399486541748046875f);
                float _2648 = exp2(log2(_1167) * 0.0126833133399486541748046875f);
                float _2649 = exp2(log2(_1168) * 0.0126833133399486541748046875f);
                float _2650 = _2647 + (-0.8359375f);
                float _2651 = _2648 + (-0.8359375f);
                float _2652 = _2649 + (-0.8359375f);
                float _2674 = exp2(log2((isnan(0.0f) ? _2650 : (isnan(_2650) ? 0.0f : max(_2650, 0.0f))) / (18.8515625f - (_2647 * 18.6875f))) * 2.8533611297607421875f) * 4.589730739593505859375f;
                float _2675 = exp2(log2((isnan(0.0f) ? _2651 : (isnan(_2651) ? 0.0f : max(_2651, 0.0f))) / (18.8515625f - (_2648 * 18.6875f))) * 2.8533611297607421875f) * 4.589730739593505859375f;
                float _2676 = exp2(log2((isnan(0.0f) ? _2652 : (isnan(_2652) ? 0.0f : max(_2652, 0.0f))) / (18.8515625f - (_2649 * 18.6875f))) * 2.8533611297607421875f) * 4.589730739593505859375f;
                _2680 = isnan(1.0f) ? _2674 : (isnan(_2674) ? 1.0f : min(_2674, 1.0f));
                _2681 = isnan(1.0f) ? _2675 : (isnan(_2675) ? 1.0f : min(_2675, 1.0f));
                _2682 = isnan(1.0f) ? _2676 : (isnan(_2676) ? 1.0f : min(_2676, 1.0f));
            }
            else
            {
                _2680 = _1166;
                _2681 = _1167;
                _2682 = _1168;
            }
            float _2722;
            float _2723;
            float _2724;
            if (_2170)
            {
                float _2689 = exp2(log2(_1214) * 0.0126833133399486541748046875f);
                float _2690 = exp2(log2(_1215) * 0.0126833133399486541748046875f);
                float _2691 = exp2(log2(_1216) * 0.0126833133399486541748046875f);
                float _2692 = _2689 + (-0.8359375f);
                float _2693 = _2690 + (-0.8359375f);
                float _2694 = _2691 + (-0.8359375f);
                float _2716 = exp2(log2((isnan(0.0f) ? _2692 : (isnan(_2692) ? 0.0f : max(_2692, 0.0f))) / (18.8515625f - (_2689 * 18.6875f))) * 2.8533611297607421875f) * 4.589730739593505859375f;
                float _2717 = exp2(log2((isnan(0.0f) ? _2693 : (isnan(_2693) ? 0.0f : max(_2693, 0.0f))) / (18.8515625f - (_2690 * 18.6875f))) * 2.8533611297607421875f) * 4.589730739593505859375f;
                float _2718 = exp2(log2((isnan(0.0f) ? _2694 : (isnan(_2694) ? 0.0f : max(_2694, 0.0f))) / (18.8515625f - (_2691 * 18.6875f))) * 2.8533611297607421875f) * 4.589730739593505859375f;
                _2722 = isnan(1.0f) ? _2716 : (isnan(_2716) ? 1.0f : min(_2716, 1.0f));
                _2723 = isnan(1.0f) ? _2717 : (isnan(_2717) ? 1.0f : min(_2717, 1.0f));
                _2724 = isnan(1.0f) ? _2718 : (isnan(_2718) ? 1.0f : min(_2718, 1.0f));
            }
            else
            {
                _2722 = _1214;
                _2723 = _1215;
                _2724 = _1216;
            }
            float _2764;
            float _2765;
            float _2766;
            if (_2170)
            {
                float _2731 = exp2(log2(_1181) * 0.0126833133399486541748046875f);
                float _2732 = exp2(log2(_1182) * 0.0126833133399486541748046875f);
                float _2733 = exp2(log2(_1183) * 0.0126833133399486541748046875f);
                float _2734 = _2731 + (-0.8359375f);
                float _2735 = _2732 + (-0.8359375f);
                float _2736 = _2733 + (-0.8359375f);
                float _2758 = exp2(log2((isnan(0.0f) ? _2734 : (isnan(_2734) ? 0.0f : max(_2734, 0.0f))) / (18.8515625f - (_2731 * 18.6875f))) * 2.8533611297607421875f) * 4.589730739593505859375f;
                float _2759 = exp2(log2((isnan(0.0f) ? _2735 : (isnan(_2735) ? 0.0f : max(_2735, 0.0f))) / (18.8515625f - (_2732 * 18.6875f))) * 2.8533611297607421875f) * 4.589730739593505859375f;
                float _2760 = exp2(log2((isnan(0.0f) ? _2736 : (isnan(_2736) ? 0.0f : max(_2736, 0.0f))) / (18.8515625f - (_2733 * 18.6875f))) * 2.8533611297607421875f) * 4.589730739593505859375f;
                _2764 = isnan(1.0f) ? _2758 : (isnan(_2758) ? 1.0f : min(_2758, 1.0f));
                _2765 = isnan(1.0f) ? _2759 : (isnan(_2759) ? 1.0f : min(_2759, 1.0f));
                _2766 = isnan(1.0f) ? _2760 : (isnan(_2760) ? 1.0f : min(_2760, 1.0f));
            }
            else
            {
                _2764 = _1181;
                _2765 = _1182;
                _2766 = _1183;
            }
            float _2806;
            float _2807;
            float _2808;
            if (_2170)
            {
                float _2773 = exp2(log2(_1229) * 0.0126833133399486541748046875f);
                float _2774 = exp2(log2(_1230) * 0.0126833133399486541748046875f);
                float _2775 = exp2(log2(_1231) * 0.0126833133399486541748046875f);
                float _2776 = _2773 + (-0.8359375f);
                float _2777 = _2774 + (-0.8359375f);
                float _2778 = _2775 + (-0.8359375f);
                float _2800 = exp2(log2((isnan(0.0f) ? _2776 : (isnan(_2776) ? 0.0f : max(_2776, 0.0f))) / (18.8515625f - (_2773 * 18.6875f))) * 2.8533611297607421875f) * 4.589730739593505859375f;
                float _2801 = exp2(log2((isnan(0.0f) ? _2777 : (isnan(_2777) ? 0.0f : max(_2777, 0.0f))) / (18.8515625f - (_2774 * 18.6875f))) * 2.8533611297607421875f) * 4.589730739593505859375f;
                float _2802 = exp2(log2((isnan(0.0f) ? _2778 : (isnan(_2778) ? 0.0f : max(_2778, 0.0f))) / (18.8515625f - (_2775 * 18.6875f))) * 2.8533611297607421875f) * 4.589730739593505859375f;
                _2806 = isnan(1.0f) ? _2800 : (isnan(_2800) ? 1.0f : min(_2800, 1.0f));
                _2807 = isnan(1.0f) ? _2801 : (isnan(_2801) ? 1.0f : min(_2801, 1.0f));
                _2808 = isnan(1.0f) ? _2802 : (isnan(_2802) ? 1.0f : min(_2802, 1.0f));
            }
            else
            {
                _2806 = _1229;
                _2807 = _1230;
                _2808 = _1231;
            }
            float _2848;
            float _2849;
            float _2850;
            if (_2170)
            {
                float _2815 = exp2(log2(_1172) * 0.0126833133399486541748046875f);
                float _2816 = exp2(log2(_1173) * 0.0126833133399486541748046875f);
                float _2817 = exp2(log2(_1174) * 0.0126833133399486541748046875f);
                float _2818 = _2815 + (-0.8359375f);
                float _2819 = _2816 + (-0.8359375f);
                float _2820 = _2817 + (-0.8359375f);
                float _2842 = exp2(log2((isnan(0.0f) ? _2818 : (isnan(_2818) ? 0.0f : max(_2818, 0.0f))) / (18.8515625f - (_2815 * 18.6875f))) * 2.8533611297607421875f) * 4.589730739593505859375f;
                float _2843 = exp2(log2((isnan(0.0f) ? _2819 : (isnan(_2819) ? 0.0f : max(_2819, 0.0f))) / (18.8515625f - (_2816 * 18.6875f))) * 2.8533611297607421875f) * 4.589730739593505859375f;
                float _2844 = exp2(log2((isnan(0.0f) ? _2820 : (isnan(_2820) ? 0.0f : max(_2820, 0.0f))) / (18.8515625f - (_2817 * 18.6875f))) * 2.8533611297607421875f) * 4.589730739593505859375f;
                _2848 = isnan(1.0f) ? _2842 : (isnan(_2842) ? 1.0f : min(_2842, 1.0f));
                _2849 = isnan(1.0f) ? _2843 : (isnan(_2843) ? 1.0f : min(_2843, 1.0f));
                _2850 = isnan(1.0f) ? _2844 : (isnan(_2844) ? 1.0f : min(_2844, 1.0f));
            }
            else
            {
                _2848 = _1172;
                _2849 = _1173;
                _2850 = _1174;
            }
            float _2890;
            float _2891;
            float _2892;
            if (_2170)
            {
                float _2857 = exp2(log2(_1220) * 0.0126833133399486541748046875f);
                float _2858 = exp2(log2(_1221) * 0.0126833133399486541748046875f);
                float _2859 = exp2(log2(_1222) * 0.0126833133399486541748046875f);
                float _2860 = _2857 + (-0.8359375f);
                float _2861 = _2858 + (-0.8359375f);
                float _2862 = _2859 + (-0.8359375f);
                float _2884 = exp2(log2((isnan(0.0f) ? _2860 : (isnan(_2860) ? 0.0f : max(_2860, 0.0f))) / (18.8515625f - (_2857 * 18.6875f))) * 2.8533611297607421875f) * 4.589730739593505859375f;
                float _2885 = exp2(log2((isnan(0.0f) ? _2861 : (isnan(_2861) ? 0.0f : max(_2861, 0.0f))) / (18.8515625f - (_2858 * 18.6875f))) * 2.8533611297607421875f) * 4.589730739593505859375f;
                float _2886 = exp2(log2((isnan(0.0f) ? _2862 : (isnan(_2862) ? 0.0f : max(_2862, 0.0f))) / (18.8515625f - (_2859 * 18.6875f))) * 2.8533611297607421875f) * 4.589730739593505859375f;
                _2890 = isnan(1.0f) ? _2884 : (isnan(_2884) ? 1.0f : min(_2884, 1.0f));
                _2891 = isnan(1.0f) ? _2885 : (isnan(_2885) ? 1.0f : min(_2885, 1.0f));
                _2892 = isnan(1.0f) ? _2886 : (isnan(_2886) ? 1.0f : min(_2886, 1.0f));
            }
            else
            {
                _2890 = _1220;
                _2891 = _1221;
                _2892 = _1222;
            }
            float _2893 = isnan(0.0f) ? _2680 : (isnan(_2680) ? 0.0f : max(_2680, 0.0f));
            float _2894 = isnan(0.0f) ? _2681 : (isnan(_2681) ? 0.0f : max(_2681, 0.0f));
            float _2895 = isnan(0.0f) ? _2682 : (isnan(_2682) ? 0.0f : max(_2682, 0.0f));
            float _2896 = isnan(0.0f) ? _2722 : (isnan(_2722) ? 0.0f : max(_2722, 0.0f));
            uint _2917 = uint(min(int(uint(max(int(uint(int((isnan(1.0f) ? _2893 : (isnan(_2893) ? 1.0f : min(_2893, 1.0f))) * 255.0f)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _2918 = uint(min(int(uint(max(int(uint(int((isnan(1.0f) ? _2894 : (isnan(_2894) ? 1.0f : min(_2894, 1.0f))) * 255.0f)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _2919 = uint(min(int(uint(max(int(uint(int((isnan(1.0f) ? _2895 : (isnan(_2895) ? 1.0f : min(_2895, 1.0f))) * 255.0f)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _2920 = uint(min(int(uint(max(int(uint(int((isnan(1.0f) ? _2896 : (isnan(_2896) ? 1.0f : min(_2896, 1.0f))) * 255.0f)) + 4294967168u), int(4294967168u)))), int(127u)));
            float _2921 = isnan(0.0f) ? _2723 : (isnan(_2723) ? 0.0f : max(_2723, 0.0f));
            float _2922 = isnan(0.0f) ? _2724 : (isnan(_2724) ? 0.0f : max(_2724, 0.0f));
            float _2923 = isnan(0.0f) ? _2764 : (isnan(_2764) ? 0.0f : max(_2764, 0.0f));
            float _2924 = isnan(0.0f) ? _2765 : (isnan(_2765) ? 0.0f : max(_2765, 0.0f));
            uint _2945 = uint(min(int(uint(max(int(uint(int((isnan(1.0f) ? _2921 : (isnan(_2921) ? 1.0f : min(_2921, 1.0f))) * 255.0f)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _2946 = uint(min(int(uint(max(int(uint(int((isnan(1.0f) ? _2922 : (isnan(_2922) ? 1.0f : min(_2922, 1.0f))) * 255.0f)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _2947 = uint(min(int(uint(max(int(uint(int((isnan(1.0f) ? _2923 : (isnan(_2923) ? 1.0f : min(_2923, 1.0f))) * 255.0f)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _2948 = uint(min(int(uint(max(int(uint(int((isnan(1.0f) ? _2924 : (isnan(_2924) ? 1.0f : min(_2924, 1.0f))) * 255.0f)) + 4294967168u), int(4294967168u)))), int(127u)));
            float _2949 = isnan(0.0f) ? _2766 : (isnan(_2766) ? 0.0f : max(_2766, 0.0f));
            float _2950 = isnan(0.0f) ? _2806 : (isnan(_2806) ? 0.0f : max(_2806, 0.0f));
            float _2951 = isnan(0.0f) ? _2807 : (isnan(_2807) ? 0.0f : max(_2807, 0.0f));
            float _2952 = isnan(0.0f) ? _2808 : (isnan(_2808) ? 0.0f : max(_2808, 0.0f));
            uint _2973 = uint(min(int(uint(max(int(uint(int((isnan(1.0f) ? _2949 : (isnan(_2949) ? 1.0f : min(_2949, 1.0f))) * 255.0f)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _2974 = uint(min(int(uint(max(int(uint(int((isnan(1.0f) ? _2950 : (isnan(_2950) ? 1.0f : min(_2950, 1.0f))) * 255.0f)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _2975 = uint(min(int(uint(max(int(uint(int((isnan(1.0f) ? _2951 : (isnan(_2951) ? 1.0f : min(_2951, 1.0f))) * 255.0f)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _2976 = uint(min(int(uint(max(int(uint(int((isnan(1.0f) ? _2952 : (isnan(_2952) ? 1.0f : min(_2952, 1.0f))) * 255.0f)) + 4294967168u), int(4294967168u)))), int(127u)));
            float _2977 = isnan(0.0f) ? _1131 : (isnan(_1131) ? 0.0f : max(_1131, 0.0f));
            float _2978 = isnan(0.0f) ? _2848 : (isnan(_2848) ? 0.0f : max(_2848, 0.0f));
            float _2979 = isnan(0.0f) ? _2849 : (isnan(_2849) ? 0.0f : max(_2849, 0.0f));
            float _2980 = isnan(0.0f) ? _2850 : (isnan(_2850) ? 0.0f : max(_2850, 0.0f));
            uint _3001 = uint(min(int(uint(max(int(uint(int((isnan(1.0f) ? _2977 : (isnan(_2977) ? 1.0f : min(_2977, 1.0f))) * 255.0f)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _3002 = uint(min(int(uint(max(int(uint(int((isnan(1.0f) ? _2978 : (isnan(_2978) ? 1.0f : min(_2978, 1.0f))) * 255.0f)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _3003 = uint(min(int(uint(max(int(uint(int((isnan(1.0f) ? _2979 : (isnan(_2979) ? 1.0f : min(_2979, 1.0f))) * 255.0f)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _3004 = uint(min(int(uint(max(int(uint(int((isnan(1.0f) ? _2980 : (isnan(_2980) ? 1.0f : min(_2980, 1.0f))) * 255.0f)) + 4294967168u), int(4294967168u)))), int(127u)));
            float _3005 = isnan(0.0f) ? _2890 : (isnan(_2890) ? 0.0f : max(_2890, 0.0f));
            float _3006 = isnan(0.0f) ? _2891 : (isnan(_2891) ? 0.0f : max(_2891, 0.0f));
            float _3007 = isnan(0.0f) ? _2892 : (isnan(_2892) ? 0.0f : max(_2892, 0.0f));
            uint _3023 = uint(min(int(uint(max(int(uint(int((isnan(1.0f) ? _3005 : (isnan(_3005) ? 1.0f : min(_3005, 1.0f))) * 255.0f)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _3024 = uint(min(int(uint(max(int(uint(int((isnan(1.0f) ? _3006 : (isnan(_3006) ? 1.0f : min(_3006, 1.0f))) * 255.0f)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _3025 = uint(min(int(uint(max(int(uint(int((isnan(1.0f) ? _3007 : (isnan(_3007) ? 1.0f : min(_3007, 1.0f))) * 255.0f)) + 4294967168u), int(4294967168u)))), int(127u)));
            float _3179;
            float _3180;
            float _3181;
            if (_2170)
            {
                float _3146 = exp2(log2(_1638) * 0.0126833133399486541748046875f);
                float _3147 = exp2(log2(_1639) * 0.0126833133399486541748046875f);
                float _3148 = exp2(log2(_1640) * 0.0126833133399486541748046875f);
                float _3149 = _3146 + (-0.8359375f);
                float _3150 = _3147 + (-0.8359375f);
                float _3151 = _3148 + (-0.8359375f);
                float _3173 = exp2(log2((isnan(0.0f) ? _3149 : (isnan(_3149) ? 0.0f : max(_3149, 0.0f))) / (18.8515625f - (_3146 * 18.6875f))) * 2.8533611297607421875f) * 4.589730739593505859375f;
                float _3174 = exp2(log2((isnan(0.0f) ? _3150 : (isnan(_3150) ? 0.0f : max(_3150, 0.0f))) / (18.8515625f - (_3147 * 18.6875f))) * 2.8533611297607421875f) * 4.589730739593505859375f;
                float _3175 = exp2(log2((isnan(0.0f) ? _3151 : (isnan(_3151) ? 0.0f : max(_3151, 0.0f))) / (18.8515625f - (_3148 * 18.6875f))) * 2.8533611297607421875f) * 4.589730739593505859375f;
                _3179 = isnan(1.0f) ? _3173 : (isnan(_3173) ? 1.0f : min(_3173, 1.0f));
                _3180 = isnan(1.0f) ? _3174 : (isnan(_3174) ? 1.0f : min(_3174, 1.0f));
                _3181 = isnan(1.0f) ? _3175 : (isnan(_3175) ? 1.0f : min(_3175, 1.0f));
            }
            else
            {
                _3179 = _1638;
                _3180 = _1639;
                _3181 = _1640;
            }
            float _3221;
            float _3222;
            float _3223;
            if (_2170)
            {
                float _3188 = exp2(log2(_1686) * 0.0126833133399486541748046875f);
                float _3189 = exp2(log2(_1687) * 0.0126833133399486541748046875f);
                float _3190 = exp2(log2(_1688) * 0.0126833133399486541748046875f);
                float _3191 = _3188 + (-0.8359375f);
                float _3192 = _3189 + (-0.8359375f);
                float _3193 = _3190 + (-0.8359375f);
                float _3215 = exp2(log2((isnan(0.0f) ? _3191 : (isnan(_3191) ? 0.0f : max(_3191, 0.0f))) / (18.8515625f - (_3188 * 18.6875f))) * 2.8533611297607421875f) * 4.589730739593505859375f;
                float _3216 = exp2(log2((isnan(0.0f) ? _3192 : (isnan(_3192) ? 0.0f : max(_3192, 0.0f))) / (18.8515625f - (_3189 * 18.6875f))) * 2.8533611297607421875f) * 4.589730739593505859375f;
                float _3217 = exp2(log2((isnan(0.0f) ? _3193 : (isnan(_3193) ? 0.0f : max(_3193, 0.0f))) / (18.8515625f - (_3190 * 18.6875f))) * 2.8533611297607421875f) * 4.589730739593505859375f;
                _3221 = isnan(1.0f) ? _3215 : (isnan(_3215) ? 1.0f : min(_3215, 1.0f));
                _3222 = isnan(1.0f) ? _3216 : (isnan(_3216) ? 1.0f : min(_3216, 1.0f));
                _3223 = isnan(1.0f) ? _3217 : (isnan(_3217) ? 1.0f : min(_3217, 1.0f));
            }
            else
            {
                _3221 = _1686;
                _3222 = _1687;
                _3223 = _1688;
            }
            float _3263;
            float _3264;
            float _3265;
            if (_2170)
            {
                float _3230 = exp2(log2(_1653) * 0.0126833133399486541748046875f);
                float _3231 = exp2(log2(_1654) * 0.0126833133399486541748046875f);
                float _3232 = exp2(log2(_1655) * 0.0126833133399486541748046875f);
                float _3233 = _3230 + (-0.8359375f);
                float _3234 = _3231 + (-0.8359375f);
                float _3235 = _3232 + (-0.8359375f);
                float _3257 = exp2(log2((isnan(0.0f) ? _3233 : (isnan(_3233) ? 0.0f : max(_3233, 0.0f))) / (18.8515625f - (_3230 * 18.6875f))) * 2.8533611297607421875f) * 4.589730739593505859375f;
                float _3258 = exp2(log2((isnan(0.0f) ? _3234 : (isnan(_3234) ? 0.0f : max(_3234, 0.0f))) / (18.8515625f - (_3231 * 18.6875f))) * 2.8533611297607421875f) * 4.589730739593505859375f;
                float _3259 = exp2(log2((isnan(0.0f) ? _3235 : (isnan(_3235) ? 0.0f : max(_3235, 0.0f))) / (18.8515625f - (_3232 * 18.6875f))) * 2.8533611297607421875f) * 4.589730739593505859375f;
                _3263 = isnan(1.0f) ? _3257 : (isnan(_3257) ? 1.0f : min(_3257, 1.0f));
                _3264 = isnan(1.0f) ? _3258 : (isnan(_3258) ? 1.0f : min(_3258, 1.0f));
                _3265 = isnan(1.0f) ? _3259 : (isnan(_3259) ? 1.0f : min(_3259, 1.0f));
            }
            else
            {
                _3263 = _1653;
                _3264 = _1654;
                _3265 = _1655;
            }
            float _3305;
            float _3306;
            float _3307;
            if (_2170)
            {
                float _3272 = exp2(log2(_1701) * 0.0126833133399486541748046875f);
                float _3273 = exp2(log2(_1702) * 0.0126833133399486541748046875f);
                float _3274 = exp2(log2(_1703) * 0.0126833133399486541748046875f);
                float _3275 = _3272 + (-0.8359375f);
                float _3276 = _3273 + (-0.8359375f);
                float _3277 = _3274 + (-0.8359375f);
                float _3299 = exp2(log2((isnan(0.0f) ? _3275 : (isnan(_3275) ? 0.0f : max(_3275, 0.0f))) / (18.8515625f - (_3272 * 18.6875f))) * 2.8533611297607421875f) * 4.589730739593505859375f;
                float _3300 = exp2(log2((isnan(0.0f) ? _3276 : (isnan(_3276) ? 0.0f : max(_3276, 0.0f))) / (18.8515625f - (_3273 * 18.6875f))) * 2.8533611297607421875f) * 4.589730739593505859375f;
                float _3301 = exp2(log2((isnan(0.0f) ? _3277 : (isnan(_3277) ? 0.0f : max(_3277, 0.0f))) / (18.8515625f - (_3274 * 18.6875f))) * 2.8533611297607421875f) * 4.589730739593505859375f;
                _3305 = isnan(1.0f) ? _3299 : (isnan(_3299) ? 1.0f : min(_3299, 1.0f));
                _3306 = isnan(1.0f) ? _3300 : (isnan(_3300) ? 1.0f : min(_3300, 1.0f));
                _3307 = isnan(1.0f) ? _3301 : (isnan(_3301) ? 1.0f : min(_3301, 1.0f));
            }
            else
            {
                _3305 = _1701;
                _3306 = _1702;
                _3307 = _1703;
            }
            float _3347;
            float _3348;
            float _3349;
            if (_2170)
            {
                float _3314 = exp2(log2(_1644) * 0.0126833133399486541748046875f);
                float _3315 = exp2(log2(_1645) * 0.0126833133399486541748046875f);
                float _3316 = exp2(log2(_1646) * 0.0126833133399486541748046875f);
                float _3317 = _3314 + (-0.8359375f);
                float _3318 = _3315 + (-0.8359375f);
                float _3319 = _3316 + (-0.8359375f);
                float _3341 = exp2(log2((isnan(0.0f) ? _3317 : (isnan(_3317) ? 0.0f : max(_3317, 0.0f))) / (18.8515625f - (_3314 * 18.6875f))) * 2.8533611297607421875f) * 4.589730739593505859375f;
                float _3342 = exp2(log2((isnan(0.0f) ? _3318 : (isnan(_3318) ? 0.0f : max(_3318, 0.0f))) / (18.8515625f - (_3315 * 18.6875f))) * 2.8533611297607421875f) * 4.589730739593505859375f;
                float _3343 = exp2(log2((isnan(0.0f) ? _3319 : (isnan(_3319) ? 0.0f : max(_3319, 0.0f))) / (18.8515625f - (_3316 * 18.6875f))) * 2.8533611297607421875f) * 4.589730739593505859375f;
                _3347 = isnan(1.0f) ? _3341 : (isnan(_3341) ? 1.0f : min(_3341, 1.0f));
                _3348 = isnan(1.0f) ? _3342 : (isnan(_3342) ? 1.0f : min(_3342, 1.0f));
                _3349 = isnan(1.0f) ? _3343 : (isnan(_3343) ? 1.0f : min(_3343, 1.0f));
            }
            else
            {
                _3347 = _1644;
                _3348 = _1645;
                _3349 = _1646;
            }
            float _3389;
            float _3390;
            float _3391;
            if (_2170)
            {
                float _3356 = exp2(log2(_1692) * 0.0126833133399486541748046875f);
                float _3357 = exp2(log2(_1693) * 0.0126833133399486541748046875f);
                float _3358 = exp2(log2(_1694) * 0.0126833133399486541748046875f);
                float _3359 = _3356 + (-0.8359375f);
                float _3360 = _3357 + (-0.8359375f);
                float _3361 = _3358 + (-0.8359375f);
                float _3383 = exp2(log2((isnan(0.0f) ? _3359 : (isnan(_3359) ? 0.0f : max(_3359, 0.0f))) / (18.8515625f - (_3356 * 18.6875f))) * 2.8533611297607421875f) * 4.589730739593505859375f;
                float _3384 = exp2(log2((isnan(0.0f) ? _3360 : (isnan(_3360) ? 0.0f : max(_3360, 0.0f))) / (18.8515625f - (_3357 * 18.6875f))) * 2.8533611297607421875f) * 4.589730739593505859375f;
                float _3385 = exp2(log2((isnan(0.0f) ? _3361 : (isnan(_3361) ? 0.0f : max(_3361, 0.0f))) / (18.8515625f - (_3358 * 18.6875f))) * 2.8533611297607421875f) * 4.589730739593505859375f;
                _3389 = isnan(1.0f) ? _3383 : (isnan(_3383) ? 1.0f : min(_3383, 1.0f));
                _3390 = isnan(1.0f) ? _3384 : (isnan(_3384) ? 1.0f : min(_3384, 1.0f));
                _3391 = isnan(1.0f) ? _3385 : (isnan(_3385) ? 1.0f : min(_3385, 1.0f));
            }
            else
            {
                _3389 = _1692;
                _3390 = _1693;
                _3391 = _1694;
            }
            float _3392 = isnan(0.0f) ? _3179 : (isnan(_3179) ? 0.0f : max(_3179, 0.0f));
            float _3393 = isnan(0.0f) ? _3180 : (isnan(_3180) ? 0.0f : max(_3180, 0.0f));
            float _3394 = isnan(0.0f) ? _3181 : (isnan(_3181) ? 0.0f : max(_3181, 0.0f));
            float _3395 = isnan(0.0f) ? _3221 : (isnan(_3221) ? 0.0f : max(_3221, 0.0f));
            uint _3416 = uint(min(int(uint(max(int(uint(int((isnan(1.0f) ? _3392 : (isnan(_3392) ? 1.0f : min(_3392, 1.0f))) * 255.0f)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _3417 = uint(min(int(uint(max(int(uint(int((isnan(1.0f) ? _3393 : (isnan(_3393) ? 1.0f : min(_3393, 1.0f))) * 255.0f)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _3418 = uint(min(int(uint(max(int(uint(int((isnan(1.0f) ? _3394 : (isnan(_3394) ? 1.0f : min(_3394, 1.0f))) * 255.0f)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _3419 = uint(min(int(uint(max(int(uint(int((isnan(1.0f) ? _3395 : (isnan(_3395) ? 1.0f : min(_3395, 1.0f))) * 255.0f)) + 4294967168u), int(4294967168u)))), int(127u)));
            float _3420 = isnan(0.0f) ? _3222 : (isnan(_3222) ? 0.0f : max(_3222, 0.0f));
            float _3421 = isnan(0.0f) ? _3223 : (isnan(_3223) ? 0.0f : max(_3223, 0.0f));
            float _3422 = isnan(0.0f) ? _3263 : (isnan(_3263) ? 0.0f : max(_3263, 0.0f));
            float _3423 = isnan(0.0f) ? _3264 : (isnan(_3264) ? 0.0f : max(_3264, 0.0f));
            uint _3444 = uint(min(int(uint(max(int(uint(int((isnan(1.0f) ? _3420 : (isnan(_3420) ? 1.0f : min(_3420, 1.0f))) * 255.0f)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _3445 = uint(min(int(uint(max(int(uint(int((isnan(1.0f) ? _3421 : (isnan(_3421) ? 1.0f : min(_3421, 1.0f))) * 255.0f)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _3446 = uint(min(int(uint(max(int(uint(int((isnan(1.0f) ? _3422 : (isnan(_3422) ? 1.0f : min(_3422, 1.0f))) * 255.0f)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _3447 = uint(min(int(uint(max(int(uint(int((isnan(1.0f) ? _3423 : (isnan(_3423) ? 1.0f : min(_3423, 1.0f))) * 255.0f)) + 4294967168u), int(4294967168u)))), int(127u)));
            float _3448 = isnan(0.0f) ? _3265 : (isnan(_3265) ? 0.0f : max(_3265, 0.0f));
            float _3449 = isnan(0.0f) ? _3305 : (isnan(_3305) ? 0.0f : max(_3305, 0.0f));
            float _3450 = isnan(0.0f) ? _3306 : (isnan(_3306) ? 0.0f : max(_3306, 0.0f));
            float _3451 = isnan(0.0f) ? _3307 : (isnan(_3307) ? 0.0f : max(_3307, 0.0f));
            uint _3472 = uint(min(int(uint(max(int(uint(int((isnan(1.0f) ? _3448 : (isnan(_3448) ? 1.0f : min(_3448, 1.0f))) * 255.0f)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _3473 = uint(min(int(uint(max(int(uint(int((isnan(1.0f) ? _3449 : (isnan(_3449) ? 1.0f : min(_3449, 1.0f))) * 255.0f)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _3474 = uint(min(int(uint(max(int(uint(int((isnan(1.0f) ? _3450 : (isnan(_3450) ? 1.0f : min(_3450, 1.0f))) * 255.0f)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _3475 = uint(min(int(uint(max(int(uint(int((isnan(1.0f) ? _3451 : (isnan(_3451) ? 1.0f : min(_3451, 1.0f))) * 255.0f)) + 4294967168u), int(4294967168u)))), int(127u)));
            float _3476 = isnan(0.0f) ? _1603 : (isnan(_1603) ? 0.0f : max(_1603, 0.0f));
            float _3477 = isnan(0.0f) ? _3347 : (isnan(_3347) ? 0.0f : max(_3347, 0.0f));
            float _3478 = isnan(0.0f) ? _3348 : (isnan(_3348) ? 0.0f : max(_3348, 0.0f));
            float _3479 = isnan(0.0f) ? _3349 : (isnan(_3349) ? 0.0f : max(_3349, 0.0f));
            uint _3500 = uint(min(int(uint(max(int(uint(int((isnan(1.0f) ? _3476 : (isnan(_3476) ? 1.0f : min(_3476, 1.0f))) * 255.0f)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _3501 = uint(min(int(uint(max(int(uint(int((isnan(1.0f) ? _3477 : (isnan(_3477) ? 1.0f : min(_3477, 1.0f))) * 255.0f)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _3502 = uint(min(int(uint(max(int(uint(int((isnan(1.0f) ? _3478 : (isnan(_3478) ? 1.0f : min(_3478, 1.0f))) * 255.0f)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _3503 = uint(min(int(uint(max(int(uint(int((isnan(1.0f) ? _3479 : (isnan(_3479) ? 1.0f : min(_3479, 1.0f))) * 255.0f)) + 4294967168u), int(4294967168u)))), int(127u)));
            float _3504 = isnan(0.0f) ? _3389 : (isnan(_3389) ? 0.0f : max(_3389, 0.0f));
            float _3505 = isnan(0.0f) ? _3390 : (isnan(_3390) ? 0.0f : max(_3390, 0.0f));
            float _3506 = isnan(0.0f) ? _3391 : (isnan(_3391) ? 0.0f : max(_3391, 0.0f));
            uint _3522 = uint(min(int(uint(max(int(uint(int((isnan(1.0f) ? _3504 : (isnan(_3504) ? 1.0f : min(_3504, 1.0f))) * 255.0f)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _3523 = uint(min(int(uint(max(int(uint(int((isnan(1.0f) ? _3505 : (isnan(_3505) ? 1.0f : min(_3505, 1.0f))) * 255.0f)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _3524 = uint(min(int(uint(max(int(uint(int((isnan(1.0f) ? _3506 : (isnan(_3506) ? 1.0f : min(_3506, 1.0f))) * 255.0f)) + 4294967168u), int(4294967168u)))), int(127u)));
            float _3678;
            float _3679;
            float _3680;
            if (_2170)
            {
                float _3645 = exp2(log2(_2070) * 0.0126833133399486541748046875f);
                float _3646 = exp2(log2(_2071) * 0.0126833133399486541748046875f);
                float _3647 = exp2(log2(_2072) * 0.0126833133399486541748046875f);
                float _3648 = _3645 + (-0.8359375f);
                float _3649 = _3646 + (-0.8359375f);
                float _3650 = _3647 + (-0.8359375f);
                float _3672 = exp2(log2((isnan(0.0f) ? _3648 : (isnan(_3648) ? 0.0f : max(_3648, 0.0f))) / (18.8515625f - (_3645 * 18.6875f))) * 2.8533611297607421875f) * 4.589730739593505859375f;
                float _3673 = exp2(log2((isnan(0.0f) ? _3649 : (isnan(_3649) ? 0.0f : max(_3649, 0.0f))) / (18.8515625f - (_3646 * 18.6875f))) * 2.8533611297607421875f) * 4.589730739593505859375f;
                float _3674 = exp2(log2((isnan(0.0f) ? _3650 : (isnan(_3650) ? 0.0f : max(_3650, 0.0f))) / (18.8515625f - (_3647 * 18.6875f))) * 2.8533611297607421875f) * 4.589730739593505859375f;
                _3678 = isnan(1.0f) ? _3672 : (isnan(_3672) ? 1.0f : min(_3672, 1.0f));
                _3679 = isnan(1.0f) ? _3673 : (isnan(_3673) ? 1.0f : min(_3673, 1.0f));
                _3680 = isnan(1.0f) ? _3674 : (isnan(_3674) ? 1.0f : min(_3674, 1.0f));
            }
            else
            {
                _3678 = _2070;
                _3679 = _2071;
                _3680 = _2072;
            }
            float _3720;
            float _3721;
            float _3722;
            if (_2170)
            {
                float _3687 = exp2(log2(_2117) * 0.0126833133399486541748046875f);
                float _3688 = exp2(log2(_2118) * 0.0126833133399486541748046875f);
                float _3689 = exp2(log2(_2119) * 0.0126833133399486541748046875f);
                float _3690 = _3687 + (-0.8359375f);
                float _3691 = _3688 + (-0.8359375f);
                float _3692 = _3689 + (-0.8359375f);
                float _3714 = exp2(log2((isnan(0.0f) ? _3690 : (isnan(_3690) ? 0.0f : max(_3690, 0.0f))) / (18.8515625f - (_3687 * 18.6875f))) * 2.8533611297607421875f) * 4.589730739593505859375f;
                float _3715 = exp2(log2((isnan(0.0f) ? _3691 : (isnan(_3691) ? 0.0f : max(_3691, 0.0f))) / (18.8515625f - (_3688 * 18.6875f))) * 2.8533611297607421875f) * 4.589730739593505859375f;
                float _3716 = exp2(log2((isnan(0.0f) ? _3692 : (isnan(_3692) ? 0.0f : max(_3692, 0.0f))) / (18.8515625f - (_3689 * 18.6875f))) * 2.8533611297607421875f) * 4.589730739593505859375f;
                _3720 = isnan(1.0f) ? _3714 : (isnan(_3714) ? 1.0f : min(_3714, 1.0f));
                _3721 = isnan(1.0f) ? _3715 : (isnan(_3715) ? 1.0f : min(_3715, 1.0f));
                _3722 = isnan(1.0f) ? _3716 : (isnan(_3716) ? 1.0f : min(_3716, 1.0f));
            }
            else
            {
                _3720 = _2117;
                _3721 = _2118;
                _3722 = _2119;
            }
            float _3762;
            float _3763;
            float _3764;
            if (_2170)
            {
                float _3729 = exp2(log2(_2084) * 0.0126833133399486541748046875f);
                float _3730 = exp2(log2(_2085) * 0.0126833133399486541748046875f);
                float _3731 = exp2(log2(_2086) * 0.0126833133399486541748046875f);
                float _3732 = _3729 + (-0.8359375f);
                float _3733 = _3730 + (-0.8359375f);
                float _3734 = _3731 + (-0.8359375f);
                float _3756 = exp2(log2((isnan(0.0f) ? _3732 : (isnan(_3732) ? 0.0f : max(_3732, 0.0f))) / (18.8515625f - (_3729 * 18.6875f))) * 2.8533611297607421875f) * 4.589730739593505859375f;
                float _3757 = exp2(log2((isnan(0.0f) ? _3733 : (isnan(_3733) ? 0.0f : max(_3733, 0.0f))) / (18.8515625f - (_3730 * 18.6875f))) * 2.8533611297607421875f) * 4.589730739593505859375f;
                float _3758 = exp2(log2((isnan(0.0f) ? _3734 : (isnan(_3734) ? 0.0f : max(_3734, 0.0f))) / (18.8515625f - (_3731 * 18.6875f))) * 2.8533611297607421875f) * 4.589730739593505859375f;
                _3762 = isnan(1.0f) ? _3756 : (isnan(_3756) ? 1.0f : min(_3756, 1.0f));
                _3763 = isnan(1.0f) ? _3757 : (isnan(_3757) ? 1.0f : min(_3757, 1.0f));
                _3764 = isnan(1.0f) ? _3758 : (isnan(_3758) ? 1.0f : min(_3758, 1.0f));
            }
            else
            {
                _3762 = _2084;
                _3763 = _2085;
                _3764 = _2086;
            }
            float _3804;
            float _3805;
            float _3806;
            if (_2170)
            {
                float _3771 = exp2(log2(_2131) * 0.0126833133399486541748046875f);
                float _3772 = exp2(log2(_2132) * 0.0126833133399486541748046875f);
                float _3773 = exp2(log2(_2133) * 0.0126833133399486541748046875f);
                float _3774 = _3771 + (-0.8359375f);
                float _3775 = _3772 + (-0.8359375f);
                float _3776 = _3773 + (-0.8359375f);
                float _3798 = exp2(log2((isnan(0.0f) ? _3774 : (isnan(_3774) ? 0.0f : max(_3774, 0.0f))) / (18.8515625f - (_3771 * 18.6875f))) * 2.8533611297607421875f) * 4.589730739593505859375f;
                float _3799 = exp2(log2((isnan(0.0f) ? _3775 : (isnan(_3775) ? 0.0f : max(_3775, 0.0f))) / (18.8515625f - (_3772 * 18.6875f))) * 2.8533611297607421875f) * 4.589730739593505859375f;
                float _3800 = exp2(log2((isnan(0.0f) ? _3776 : (isnan(_3776) ? 0.0f : max(_3776, 0.0f))) / (18.8515625f - (_3773 * 18.6875f))) * 2.8533611297607421875f) * 4.589730739593505859375f;
                _3804 = isnan(1.0f) ? _3798 : (isnan(_3798) ? 1.0f : min(_3798, 1.0f));
                _3805 = isnan(1.0f) ? _3799 : (isnan(_3799) ? 1.0f : min(_3799, 1.0f));
                _3806 = isnan(1.0f) ? _3800 : (isnan(_3800) ? 1.0f : min(_3800, 1.0f));
            }
            else
            {
                _3804 = _2131;
                _3805 = _2132;
                _3806 = _2133;
            }
            float _3846;
            float _3847;
            float _3848;
            if (_2170)
            {
                float _3813 = exp2(log2(_2075) * 0.0126833133399486541748046875f);
                float _3814 = exp2(log2(_2076) * 0.0126833133399486541748046875f);
                float _3815 = exp2(log2(_2077) * 0.0126833133399486541748046875f);
                float _3816 = _3813 + (-0.8359375f);
                float _3817 = _3814 + (-0.8359375f);
                float _3818 = _3815 + (-0.8359375f);
                float _3840 = exp2(log2((isnan(0.0f) ? _3816 : (isnan(_3816) ? 0.0f : max(_3816, 0.0f))) / (18.8515625f - (_3813 * 18.6875f))) * 2.8533611297607421875f) * 4.589730739593505859375f;
                float _3841 = exp2(log2((isnan(0.0f) ? _3817 : (isnan(_3817) ? 0.0f : max(_3817, 0.0f))) / (18.8515625f - (_3814 * 18.6875f))) * 2.8533611297607421875f) * 4.589730739593505859375f;
                float _3842 = exp2(log2((isnan(0.0f) ? _3818 : (isnan(_3818) ? 0.0f : max(_3818, 0.0f))) / (18.8515625f - (_3815 * 18.6875f))) * 2.8533611297607421875f) * 4.589730739593505859375f;
                _3846 = isnan(1.0f) ? _3840 : (isnan(_3840) ? 1.0f : min(_3840, 1.0f));
                _3847 = isnan(1.0f) ? _3841 : (isnan(_3841) ? 1.0f : min(_3841, 1.0f));
                _3848 = isnan(1.0f) ? _3842 : (isnan(_3842) ? 1.0f : min(_3842, 1.0f));
            }
            else
            {
                _3846 = _2075;
                _3847 = _2076;
                _3848 = _2077;
            }
            float _3888;
            float _3889;
            float _3890;
            if (_2170)
            {
                float _3855 = exp2(log2(_2122) * 0.0126833133399486541748046875f);
                float _3856 = exp2(log2(_2123) * 0.0126833133399486541748046875f);
                float _3857 = exp2(log2(_2124) * 0.0126833133399486541748046875f);
                float _3858 = _3855 + (-0.8359375f);
                float _3859 = _3856 + (-0.8359375f);
                float _3860 = _3857 + (-0.8359375f);
                float _3882 = exp2(log2((isnan(0.0f) ? _3858 : (isnan(_3858) ? 0.0f : max(_3858, 0.0f))) / (18.8515625f - (_3855 * 18.6875f))) * 2.8533611297607421875f) * 4.589730739593505859375f;
                float _3883 = exp2(log2((isnan(0.0f) ? _3859 : (isnan(_3859) ? 0.0f : max(_3859, 0.0f))) / (18.8515625f - (_3856 * 18.6875f))) * 2.8533611297607421875f) * 4.589730739593505859375f;
                float _3884 = exp2(log2((isnan(0.0f) ? _3860 : (isnan(_3860) ? 0.0f : max(_3860, 0.0f))) / (18.8515625f - (_3857 * 18.6875f))) * 2.8533611297607421875f) * 4.589730739593505859375f;
                _3888 = isnan(1.0f) ? _3882 : (isnan(_3882) ? 1.0f : min(_3882, 1.0f));
                _3889 = isnan(1.0f) ? _3883 : (isnan(_3883) ? 1.0f : min(_3883, 1.0f));
                _3890 = isnan(1.0f) ? _3884 : (isnan(_3884) ? 1.0f : min(_3884, 1.0f));
            }
            else
            {
                _3888 = _2122;
                _3889 = _2123;
                _3890 = _2124;
            }
            float _3891 = isnan(0.0f) ? _3678 : (isnan(_3678) ? 0.0f : max(_3678, 0.0f));
            float _3892 = isnan(0.0f) ? _3679 : (isnan(_3679) ? 0.0f : max(_3679, 0.0f));
            float _3893 = isnan(0.0f) ? _3680 : (isnan(_3680) ? 0.0f : max(_3680, 0.0f));
            float _3894 = isnan(0.0f) ? _3720 : (isnan(_3720) ? 0.0f : max(_3720, 0.0f));
            uint _3915 = uint(min(int(uint(max(int(uint(int((isnan(1.0f) ? _3891 : (isnan(_3891) ? 1.0f : min(_3891, 1.0f))) * 255.0f)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _3916 = uint(min(int(uint(max(int(uint(int((isnan(1.0f) ? _3892 : (isnan(_3892) ? 1.0f : min(_3892, 1.0f))) * 255.0f)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _3917 = uint(min(int(uint(max(int(uint(int((isnan(1.0f) ? _3893 : (isnan(_3893) ? 1.0f : min(_3893, 1.0f))) * 255.0f)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _3918 = uint(min(int(uint(max(int(uint(int((isnan(1.0f) ? _3894 : (isnan(_3894) ? 1.0f : min(_3894, 1.0f))) * 255.0f)) + 4294967168u), int(4294967168u)))), int(127u)));
            float _3919 = isnan(0.0f) ? _3721 : (isnan(_3721) ? 0.0f : max(_3721, 0.0f));
            float _3920 = isnan(0.0f) ? _3722 : (isnan(_3722) ? 0.0f : max(_3722, 0.0f));
            float _3921 = isnan(0.0f) ? _3762 : (isnan(_3762) ? 0.0f : max(_3762, 0.0f));
            float _3922 = isnan(0.0f) ? _3763 : (isnan(_3763) ? 0.0f : max(_3763, 0.0f));
            uint _3943 = uint(min(int(uint(max(int(uint(int((isnan(1.0f) ? _3919 : (isnan(_3919) ? 1.0f : min(_3919, 1.0f))) * 255.0f)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _3944 = uint(min(int(uint(max(int(uint(int((isnan(1.0f) ? _3920 : (isnan(_3920) ? 1.0f : min(_3920, 1.0f))) * 255.0f)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _3945 = uint(min(int(uint(max(int(uint(int((isnan(1.0f) ? _3921 : (isnan(_3921) ? 1.0f : min(_3921, 1.0f))) * 255.0f)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _3946 = uint(min(int(uint(max(int(uint(int((isnan(1.0f) ? _3922 : (isnan(_3922) ? 1.0f : min(_3922, 1.0f))) * 255.0f)) + 4294967168u), int(4294967168u)))), int(127u)));
            float _3947 = isnan(0.0f) ? _3764 : (isnan(_3764) ? 0.0f : max(_3764, 0.0f));
            float _3948 = isnan(0.0f) ? _3804 : (isnan(_3804) ? 0.0f : max(_3804, 0.0f));
            float _3949 = isnan(0.0f) ? _3805 : (isnan(_3805) ? 0.0f : max(_3805, 0.0f));
            float _3950 = isnan(0.0f) ? _3806 : (isnan(_3806) ? 0.0f : max(_3806, 0.0f));
            uint _3971 = uint(min(int(uint(max(int(uint(int((isnan(1.0f) ? _3947 : (isnan(_3947) ? 1.0f : min(_3947, 1.0f))) * 255.0f)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _3972 = uint(min(int(uint(max(int(uint(int((isnan(1.0f) ? _3948 : (isnan(_3948) ? 1.0f : min(_3948, 1.0f))) * 255.0f)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _3973 = uint(min(int(uint(max(int(uint(int((isnan(1.0f) ? _3949 : (isnan(_3949) ? 1.0f : min(_3949, 1.0f))) * 255.0f)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _3974 = uint(min(int(uint(max(int(uint(int((isnan(1.0f) ? _3950 : (isnan(_3950) ? 1.0f : min(_3950, 1.0f))) * 255.0f)) + 4294967168u), int(4294967168u)))), int(127u)));
            float _3975 = isnan(0.0f) ? _2036 : (isnan(_2036) ? 0.0f : max(_2036, 0.0f));
            float _3976 = isnan(0.0f) ? _3846 : (isnan(_3846) ? 0.0f : max(_3846, 0.0f));
            float _3977 = isnan(0.0f) ? _3847 : (isnan(_3847) ? 0.0f : max(_3847, 0.0f));
            float _3978 = isnan(0.0f) ? _3848 : (isnan(_3848) ? 0.0f : max(_3848, 0.0f));
            uint _3999 = uint(min(int(uint(max(int(uint(int((isnan(1.0f) ? _3975 : (isnan(_3975) ? 1.0f : min(_3975, 1.0f))) * 255.0f)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _4000 = uint(min(int(uint(max(int(uint(int((isnan(1.0f) ? _3976 : (isnan(_3976) ? 1.0f : min(_3976, 1.0f))) * 255.0f)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _4001 = uint(min(int(uint(max(int(uint(int((isnan(1.0f) ? _3977 : (isnan(_3977) ? 1.0f : min(_3977, 1.0f))) * 255.0f)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _4002 = uint(min(int(uint(max(int(uint(int((isnan(1.0f) ? _3978 : (isnan(_3978) ? 1.0f : min(_3978, 1.0f))) * 255.0f)) + 4294967168u), int(4294967168u)))), int(127u)));
            float _4003 = isnan(0.0f) ? _3888 : (isnan(_3888) ? 0.0f : max(_3888, 0.0f));
            float _4004 = isnan(0.0f) ? _3889 : (isnan(_3889) ? 0.0f : max(_3889, 0.0f));
            float _4005 = isnan(0.0f) ? _3890 : (isnan(_3890) ? 0.0f : max(_3890, 0.0f));
            uint _4021 = uint(min(int(uint(max(int(uint(int((isnan(1.0f) ? _4003 : (isnan(_4003) ? 1.0f : min(_4003, 1.0f))) * 255.0f)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _4022 = uint(min(int(uint(max(int(uint(int((isnan(1.0f) ? _4004 : (isnan(_4004) ? 1.0f : min(_4004, 1.0f))) * 255.0f)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _4023 = uint(min(int(uint(max(int(uint(int((isnan(1.0f) ? _4005 : (isnan(_4005) ? 1.0f : min(_4005, 1.0f))) * 255.0f)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _4030 = (((((_2455 >> 31u) << 7u) | (_2455 & 127u)) | ((((_2917 >> 31u) << 7u) | (_2917 & 127u)) << 8u)) | ((((_3416 >> 31u) << 7u) | (_3416 & 127u)) << 16u)) | ((((_3915 >> 31u) << 7u) | (_3915 & 127u)) << 24u);
            uint _4036 = (((((_2457 >> 31u) << 7u) | (_2457 & 127u)) | ((((_2918 >> 31u) << 7u) | (_2918 & 127u)) << 8u)) | ((((_3417 >> 31u) << 7u) | (_3417 & 127u)) << 16u)) | ((((_3916 >> 31u) << 7u) | (_3916 & 127u)) << 24u);
            uint _4042 = (((((_2458 >> 31u) << 7u) | (_2458 & 127u)) | ((((_2919 >> 31u) << 7u) | (_2919 & 127u)) << 8u)) | ((((_3418 >> 31u) << 7u) | (_3418 & 127u)) << 16u)) | ((((_3917 >> 31u) << 7u) | (_3917 & 127u)) << 24u);
            uint _4048 = (((((_2459 >> 31u) << 7u) | (_2459 & 127u)) | ((((_2920 >> 31u) << 7u) | (_2920 & 127u)) << 8u)) | ((((_3419 >> 31u) << 7u) | (_3419 & 127u)) << 16u)) | ((((_3918 >> 31u) << 7u) | (_3918 & 127u)) << 24u);
            uint _4054 = (((((_2484 >> 31u) << 7u) | (_2484 & 127u)) | ((((_2945 >> 31u) << 7u) | (_2945 & 127u)) << 8u)) | ((((_3444 >> 31u) << 7u) | (_3444 & 127u)) << 16u)) | ((((_3943 >> 31u) << 7u) | (_3943 & 127u)) << 24u);
            uint _4060 = (((((_2485 >> 31u) << 7u) | (_2485 & 127u)) | ((((_2946 >> 31u) << 7u) | (_2946 & 127u)) << 8u)) | ((((_3445 >> 31u) << 7u) | (_3445 & 127u)) << 16u)) | ((((_3944 >> 31u) << 7u) | (_3944 & 127u)) << 24u);
            uint _4066 = (((((_2486 >> 31u) << 7u) | (_2486 & 127u)) | ((((_2947 >> 31u) << 7u) | (_2947 & 127u)) << 8u)) | ((((_3446 >> 31u) << 7u) | (_3446 & 127u)) << 16u)) | ((((_3945 >> 31u) << 7u) | (_3945 & 127u)) << 24u);
            uint _4072 = (((((_2487 >> 31u) << 7u) | (_2487 & 127u)) | ((((_2948 >> 31u) << 7u) | (_2948 & 127u)) << 8u)) | ((((_3447 >> 31u) << 7u) | (_3447 & 127u)) << 16u)) | ((((_3946 >> 31u) << 7u) | (_3946 & 127u)) << 24u);
            uint _4078 = (((((_2512 >> 31u) << 7u) | (_2512 & 127u)) | ((((_2973 >> 31u) << 7u) | (_2973 & 127u)) << 8u)) | ((((_3472 >> 31u) << 7u) | (_3472 & 127u)) << 16u)) | ((((_3971 >> 31u) << 7u) | (_3971 & 127u)) << 24u);
            uint _4084 = (((((_2513 >> 31u) << 7u) | (_2513 & 127u)) | ((((_2974 >> 31u) << 7u) | (_2974 & 127u)) << 8u)) | ((((_3473 >> 31u) << 7u) | (_3473 & 127u)) << 16u)) | ((((_3972 >> 31u) << 7u) | (_3972 & 127u)) << 24u);
            uint _4090 = (((((_2514 >> 31u) << 7u) | (_2514 & 127u)) | ((((_2975 >> 31u) << 7u) | (_2975 & 127u)) << 8u)) | ((((_3474 >> 31u) << 7u) | (_3474 & 127u)) << 16u)) | ((((_3973 >> 31u) << 7u) | (_3973 & 127u)) << 24u);
            uint _4096 = (((((_2515 >> 31u) << 7u) | (_2515 & 127u)) | ((((_2976 >> 31u) << 7u) | (_2976 & 127u)) << 8u)) | ((((_3475 >> 31u) << 7u) | (_3475 & 127u)) << 16u)) | ((((_3974 >> 31u) << 7u) | (_3974 & 127u)) << 24u);
            uint _4102 = (((((_2540 >> 31u) << 7u) | (_2540 & 127u)) | ((((_3001 >> 31u) << 7u) | (_3001 & 127u)) << 8u)) | ((((_3500 >> 31u) << 7u) | (_3500 & 127u)) << 16u)) | ((((_3999 >> 31u) << 7u) | (_3999 & 127u)) << 24u);
            uint _4108 = (((((_2541 >> 31u) << 7u) | (_2541 & 127u)) | ((((_3002 >> 31u) << 7u) | (_3002 & 127u)) << 8u)) | ((((_3501 >> 31u) << 7u) | (_3501 & 127u)) << 16u)) | ((((_4000 >> 31u) << 7u) | (_4000 & 127u)) << 24u);
            uint _4114 = (((((_2542 >> 31u) << 7u) | (_2542 & 127u)) | ((((_3003 >> 31u) << 7u) | (_3003 & 127u)) << 8u)) | ((((_3502 >> 31u) << 7u) | (_3502 & 127u)) << 16u)) | ((((_4001 >> 31u) << 7u) | (_4001 & 127u)) << 24u);
            uint _4120 = (((((_2543 >> 31u) << 7u) | (_2543 & 127u)) | ((((_3004 >> 31u) << 7u) | (_3004 & 127u)) << 8u)) | ((((_3503 >> 31u) << 7u) | (_3503 & 127u)) << 16u)) | ((((_4002 >> 31u) << 7u) | (_4002 & 127u)) << 24u);
            uint _4126 = (((((_2562 >> 31u) << 7u) | (_2562 & 127u)) | ((((_3023 >> 31u) << 7u) | (_3023 & 127u)) << 8u)) | ((((_3522 >> 31u) << 7u) | (_3522 & 127u)) << 16u)) | ((((_4021 >> 31u) << 7u) | (_4021 & 127u)) << 24u);
            uint _4132 = (((((_2563 >> 31u) << 7u) | (_2563 & 127u)) | ((((_3024 >> 31u) << 7u) | (_3024 & 127u)) << 8u)) | ((((_3523 >> 31u) << 7u) | (_3523 & 127u)) << 16u)) | ((((_4022 >> 31u) << 7u) | (_4022 & 127u)) << 24u);
            uint _4138 = (((((_2564 >> 31u) << 7u) | (_2564 & 127u)) | ((((_3025 >> 31u) << 7u) | (_3025 & 127u)) << 8u)) | ((((_3524 >> 31u) << 7u) | (_3524 & 127u)) << 16u)) | ((((_4023 >> 31u) << 7u) | (_4023 & 127u)) << 24u);
            uint4 _4141 = asuint(_37_m0[0u]);
            uint _4142 = _4141.x;
            uint _4143 = _4141.y;
            uint _4144 = _4141.z;
            uint _4145 = _4141.w;
            uint4 _4212 = asuint(_37_m0[1u]);
            uint _4213 = _4212.x;
            uint _4214 = _4212.y;
            uint _4215 = _4212.z;
            uint _4216 = _4212.w;
            uint4 _4283 = asuint(_37_m0[2u]);
            uint _4284 = _4283.x;
            uint _4285 = _4283.y;
            uint _4286 = _4283.z;
            uint _4287 = _4283.w;
            uint4 _4354 = asuint(_37_m0[3u]);
            uint _4355 = _4354.x;
            uint _4356 = _4354.y;
            uint _4357 = _4354.z;
            uint _4358 = _4354.w;
            uint4 _4425 = asuint(_37_m0[4u]);
            uint _4426 = _4425.x;
            uint _4427 = _4425.y;
            uint _4428 = _4425.z;
            uint _4429 = _4425.w;
            uint4 _4496 = asuint(_37_m0[5u]);
            uint _4497 = _4496.x;
            uint _4498 = _4496.y;
            uint _4499 = _4496.z;
            uint _4500 = _4496.w;
            uint4 _4567 = asuint(_37_m0[6u]);
            uint _4568 = _4567.x;
            uint _4569 = _4567.y;
            uint _4570 = _4567.z;
            uint _4571 = _4567.w;
            uint4 _4638 = asuint(_37_m0[7u]);
            uint _4639 = _4638.x;
            uint _4640 = _4638.y;
            uint _4641 = _4638.z;
            uint _4642 = _4638.w;
            uint4 _4709 = asuint(_37_m0[8u]);
            uint _4710 = _4709.x;
            uint _4711 = _4709.y;
            uint _4712 = _4709.z;
            uint _4713 = _4709.w;
            uint4 _4780 = asuint(_37_m0[9u]);
            uint _4781 = _4780.x;
            uint _4782 = _4780.y;
            uint _4783 = _4780.z;
            uint _4784 = _4780.w;
            uint4 _4851 = asuint(_37_m0[10u]);
            uint _4852 = _4851.x;
            uint _4853 = _4851.y;
            uint _4854 = _4851.z;
            uint _4855 = _4851.w;
            uint4 _4922 = asuint(_37_m0[11u]);
            uint _4923 = _4922.x;
            uint _4924 = _4922.y;
            uint _4925 = _4922.z;
            uint _4926 = _4922.w;
            uint4 _4993 = asuint(_37_m0[12u]);
            uint _4994 = _4993.x;
            uint _4995 = _4993.y;
            uint _4996 = _4993.z;
            uint _4997 = _4993.w;
            uint _5013 = (((((((((((((((0u + (spvBitfieldSExtract(_4030, 0u, 8u) * spvBitfieldSExtract(_4142, 0u, 8u))) + (spvBitfieldSExtract(_4030, 8u, 8u) * spvBitfieldSExtract(_4142, 8u, 8u))) + (spvBitfieldSExtract(_4030, 16u, 8u) * spvBitfieldSExtract(_4142, 16u, 8u))) + (spvBitfieldSExtract(_4030, 24u, 8u) * spvBitfieldSExtract(_4142, 24u, 8u))) + (spvBitfieldSExtract(_4036, 0u, 8u) * spvBitfieldSExtract(_4426, 0u, 8u))) + (spvBitfieldSExtract(_4036, 8u, 8u) * spvBitfieldSExtract(_4426, 8u, 8u))) + (spvBitfieldSExtract(_4036, 16u, 8u) * spvBitfieldSExtract(_4426, 16u, 8u))) + (spvBitfieldSExtract(_4036, 24u, 8u) * spvBitfieldSExtract(_4426, 24u, 8u))) + (spvBitfieldSExtract(_4042, 0u, 8u) * spvBitfieldSExtract(_4710, 0u, 8u))) + (spvBitfieldSExtract(_4042, 8u, 8u) * spvBitfieldSExtract(_4710, 8u, 8u))) + (spvBitfieldSExtract(_4042, 16u, 8u) * spvBitfieldSExtract(_4710, 16u, 8u))) + (spvBitfieldSExtract(_4042, 24u, 8u) * spvBitfieldSExtract(_4710, 24u, 8u))) + (spvBitfieldSExtract(_4048, 0u, 8u) * spvBitfieldSExtract(_4994, 0u, 8u))) + (spvBitfieldSExtract(_4048, 8u, 8u) * spvBitfieldSExtract(_4994, 8u, 8u))) + (spvBitfieldSExtract(_4048, 16u, 8u) * spvBitfieldSExtract(_4994, 16u, 8u))) + (spvBitfieldSExtract(_4048, 24u, 8u) * spvBitfieldSExtract(_4994, 24u, 8u));
            uint _5029 = (((((((((((((((0u + (spvBitfieldSExtract(_4030, 0u, 8u) * spvBitfieldSExtract(_4143, 0u, 8u))) + (spvBitfieldSExtract(_4030, 8u, 8u) * spvBitfieldSExtract(_4143, 8u, 8u))) + (spvBitfieldSExtract(_4030, 16u, 8u) * spvBitfieldSExtract(_4143, 16u, 8u))) + (spvBitfieldSExtract(_4030, 24u, 8u) * spvBitfieldSExtract(_4143, 24u, 8u))) + (spvBitfieldSExtract(_4036, 0u, 8u) * spvBitfieldSExtract(_4427, 0u, 8u))) + (spvBitfieldSExtract(_4036, 8u, 8u) * spvBitfieldSExtract(_4427, 8u, 8u))) + (spvBitfieldSExtract(_4036, 16u, 8u) * spvBitfieldSExtract(_4427, 16u, 8u))) + (spvBitfieldSExtract(_4036, 24u, 8u) * spvBitfieldSExtract(_4427, 24u, 8u))) + (spvBitfieldSExtract(_4042, 0u, 8u) * spvBitfieldSExtract(_4711, 0u, 8u))) + (spvBitfieldSExtract(_4042, 8u, 8u) * spvBitfieldSExtract(_4711, 8u, 8u))) + (spvBitfieldSExtract(_4042, 16u, 8u) * spvBitfieldSExtract(_4711, 16u, 8u))) + (spvBitfieldSExtract(_4042, 24u, 8u) * spvBitfieldSExtract(_4711, 24u, 8u))) + (spvBitfieldSExtract(_4048, 0u, 8u) * spvBitfieldSExtract(_4995, 0u, 8u))) + (spvBitfieldSExtract(_4048, 8u, 8u) * spvBitfieldSExtract(_4995, 8u, 8u))) + (spvBitfieldSExtract(_4048, 16u, 8u) * spvBitfieldSExtract(_4995, 16u, 8u))) + (spvBitfieldSExtract(_4048, 24u, 8u) * spvBitfieldSExtract(_4995, 24u, 8u));
            uint _5045 = (((((((((((((((0u + (spvBitfieldSExtract(_4030, 0u, 8u) * spvBitfieldSExtract(_4144, 0u, 8u))) + (spvBitfieldSExtract(_4030, 8u, 8u) * spvBitfieldSExtract(_4144, 8u, 8u))) + (spvBitfieldSExtract(_4030, 16u, 8u) * spvBitfieldSExtract(_4144, 16u, 8u))) + (spvBitfieldSExtract(_4030, 24u, 8u) * spvBitfieldSExtract(_4144, 24u, 8u))) + (spvBitfieldSExtract(_4036, 0u, 8u) * spvBitfieldSExtract(_4428, 0u, 8u))) + (spvBitfieldSExtract(_4036, 8u, 8u) * spvBitfieldSExtract(_4428, 8u, 8u))) + (spvBitfieldSExtract(_4036, 16u, 8u) * spvBitfieldSExtract(_4428, 16u, 8u))) + (spvBitfieldSExtract(_4036, 24u, 8u) * spvBitfieldSExtract(_4428, 24u, 8u))) + (spvBitfieldSExtract(_4042, 0u, 8u) * spvBitfieldSExtract(_4712, 0u, 8u))) + (spvBitfieldSExtract(_4042, 8u, 8u) * spvBitfieldSExtract(_4712, 8u, 8u))) + (spvBitfieldSExtract(_4042, 16u, 8u) * spvBitfieldSExtract(_4712, 16u, 8u))) + (spvBitfieldSExtract(_4042, 24u, 8u) * spvBitfieldSExtract(_4712, 24u, 8u))) + (spvBitfieldSExtract(_4048, 0u, 8u) * spvBitfieldSExtract(_4996, 0u, 8u))) + (spvBitfieldSExtract(_4048, 8u, 8u) * spvBitfieldSExtract(_4996, 8u, 8u))) + (spvBitfieldSExtract(_4048, 16u, 8u) * spvBitfieldSExtract(_4996, 16u, 8u))) + (spvBitfieldSExtract(_4048, 24u, 8u) * spvBitfieldSExtract(_4996, 24u, 8u));
            uint _5061 = (((((((((((((((0u + (spvBitfieldSExtract(_4030, 0u, 8u) * spvBitfieldSExtract(_4145, 0u, 8u))) + (spvBitfieldSExtract(_4030, 8u, 8u) * spvBitfieldSExtract(_4145, 8u, 8u))) + (spvBitfieldSExtract(_4030, 16u, 8u) * spvBitfieldSExtract(_4145, 16u, 8u))) + (spvBitfieldSExtract(_4030, 24u, 8u) * spvBitfieldSExtract(_4145, 24u, 8u))) + (spvBitfieldSExtract(_4036, 0u, 8u) * spvBitfieldSExtract(_4429, 0u, 8u))) + (spvBitfieldSExtract(_4036, 8u, 8u) * spvBitfieldSExtract(_4429, 8u, 8u))) + (spvBitfieldSExtract(_4036, 16u, 8u) * spvBitfieldSExtract(_4429, 16u, 8u))) + (spvBitfieldSExtract(_4036, 24u, 8u) * spvBitfieldSExtract(_4429, 24u, 8u))) + (spvBitfieldSExtract(_4042, 0u, 8u) * spvBitfieldSExtract(_4713, 0u, 8u))) + (spvBitfieldSExtract(_4042, 8u, 8u) * spvBitfieldSExtract(_4713, 8u, 8u))) + (spvBitfieldSExtract(_4042, 16u, 8u) * spvBitfieldSExtract(_4713, 16u, 8u))) + (spvBitfieldSExtract(_4042, 24u, 8u) * spvBitfieldSExtract(_4713, 24u, 8u))) + (spvBitfieldSExtract(_4048, 0u, 8u) * spvBitfieldSExtract(_4997, 0u, 8u))) + (spvBitfieldSExtract(_4048, 8u, 8u) * spvBitfieldSExtract(_4997, 8u, 8u))) + (spvBitfieldSExtract(_4048, 16u, 8u) * spvBitfieldSExtract(_4997, 16u, 8u))) + (spvBitfieldSExtract(_4048, 24u, 8u) * spvBitfieldSExtract(_4997, 24u, 8u));
            uint4 _5064 = asuint(_37_m0[13u]);
            uint _5065 = _5064.x;
            uint _5066 = _5064.y;
            uint _5067 = _5064.z;
            uint _5068 = _5064.w;
            uint _5084 = (((((((((((((((0u + (spvBitfieldSExtract(_4030, 0u, 8u) * spvBitfieldSExtract(_4213, 0u, 8u))) + (spvBitfieldSExtract(_4030, 8u, 8u) * spvBitfieldSExtract(_4213, 8u, 8u))) + (spvBitfieldSExtract(_4030, 16u, 8u) * spvBitfieldSExtract(_4213, 16u, 8u))) + (spvBitfieldSExtract(_4030, 24u, 8u) * spvBitfieldSExtract(_4213, 24u, 8u))) + (spvBitfieldSExtract(_4036, 0u, 8u) * spvBitfieldSExtract(_4497, 0u, 8u))) + (spvBitfieldSExtract(_4036, 8u, 8u) * spvBitfieldSExtract(_4497, 8u, 8u))) + (spvBitfieldSExtract(_4036, 16u, 8u) * spvBitfieldSExtract(_4497, 16u, 8u))) + (spvBitfieldSExtract(_4036, 24u, 8u) * spvBitfieldSExtract(_4497, 24u, 8u))) + (spvBitfieldSExtract(_4042, 0u, 8u) * spvBitfieldSExtract(_4781, 0u, 8u))) + (spvBitfieldSExtract(_4042, 8u, 8u) * spvBitfieldSExtract(_4781, 8u, 8u))) + (spvBitfieldSExtract(_4042, 16u, 8u) * spvBitfieldSExtract(_4781, 16u, 8u))) + (spvBitfieldSExtract(_4042, 24u, 8u) * spvBitfieldSExtract(_4781, 24u, 8u))) + (spvBitfieldSExtract(_4048, 0u, 8u) * spvBitfieldSExtract(_5065, 0u, 8u))) + (spvBitfieldSExtract(_4048, 8u, 8u) * spvBitfieldSExtract(_5065, 8u, 8u))) + (spvBitfieldSExtract(_4048, 16u, 8u) * spvBitfieldSExtract(_5065, 16u, 8u))) + (spvBitfieldSExtract(_4048, 24u, 8u) * spvBitfieldSExtract(_5065, 24u, 8u));
            uint _5100 = (((((((((((((((0u + (spvBitfieldSExtract(_4030, 0u, 8u) * spvBitfieldSExtract(_4214, 0u, 8u))) + (spvBitfieldSExtract(_4030, 8u, 8u) * spvBitfieldSExtract(_4214, 8u, 8u))) + (spvBitfieldSExtract(_4030, 16u, 8u) * spvBitfieldSExtract(_4214, 16u, 8u))) + (spvBitfieldSExtract(_4030, 24u, 8u) * spvBitfieldSExtract(_4214, 24u, 8u))) + (spvBitfieldSExtract(_4036, 0u, 8u) * spvBitfieldSExtract(_4498, 0u, 8u))) + (spvBitfieldSExtract(_4036, 8u, 8u) * spvBitfieldSExtract(_4498, 8u, 8u))) + (spvBitfieldSExtract(_4036, 16u, 8u) * spvBitfieldSExtract(_4498, 16u, 8u))) + (spvBitfieldSExtract(_4036, 24u, 8u) * spvBitfieldSExtract(_4498, 24u, 8u))) + (spvBitfieldSExtract(_4042, 0u, 8u) * spvBitfieldSExtract(_4782, 0u, 8u))) + (spvBitfieldSExtract(_4042, 8u, 8u) * spvBitfieldSExtract(_4782, 8u, 8u))) + (spvBitfieldSExtract(_4042, 16u, 8u) * spvBitfieldSExtract(_4782, 16u, 8u))) + (spvBitfieldSExtract(_4042, 24u, 8u) * spvBitfieldSExtract(_4782, 24u, 8u))) + (spvBitfieldSExtract(_4048, 0u, 8u) * spvBitfieldSExtract(_5066, 0u, 8u))) + (spvBitfieldSExtract(_4048, 8u, 8u) * spvBitfieldSExtract(_5066, 8u, 8u))) + (spvBitfieldSExtract(_4048, 16u, 8u) * spvBitfieldSExtract(_5066, 16u, 8u))) + (spvBitfieldSExtract(_4048, 24u, 8u) * spvBitfieldSExtract(_5066, 24u, 8u));
            uint _5116 = (((((((((((((((0u + (spvBitfieldSExtract(_4030, 0u, 8u) * spvBitfieldSExtract(_4215, 0u, 8u))) + (spvBitfieldSExtract(_4030, 8u, 8u) * spvBitfieldSExtract(_4215, 8u, 8u))) + (spvBitfieldSExtract(_4030, 16u, 8u) * spvBitfieldSExtract(_4215, 16u, 8u))) + (spvBitfieldSExtract(_4030, 24u, 8u) * spvBitfieldSExtract(_4215, 24u, 8u))) + (spvBitfieldSExtract(_4036, 0u, 8u) * spvBitfieldSExtract(_4499, 0u, 8u))) + (spvBitfieldSExtract(_4036, 8u, 8u) * spvBitfieldSExtract(_4499, 8u, 8u))) + (spvBitfieldSExtract(_4036, 16u, 8u) * spvBitfieldSExtract(_4499, 16u, 8u))) + (spvBitfieldSExtract(_4036, 24u, 8u) * spvBitfieldSExtract(_4499, 24u, 8u))) + (spvBitfieldSExtract(_4042, 0u, 8u) * spvBitfieldSExtract(_4783, 0u, 8u))) + (spvBitfieldSExtract(_4042, 8u, 8u) * spvBitfieldSExtract(_4783, 8u, 8u))) + (spvBitfieldSExtract(_4042, 16u, 8u) * spvBitfieldSExtract(_4783, 16u, 8u))) + (spvBitfieldSExtract(_4042, 24u, 8u) * spvBitfieldSExtract(_4783, 24u, 8u))) + (spvBitfieldSExtract(_4048, 0u, 8u) * spvBitfieldSExtract(_5067, 0u, 8u))) + (spvBitfieldSExtract(_4048, 8u, 8u) * spvBitfieldSExtract(_5067, 8u, 8u))) + (spvBitfieldSExtract(_4048, 16u, 8u) * spvBitfieldSExtract(_5067, 16u, 8u))) + (spvBitfieldSExtract(_4048, 24u, 8u) * spvBitfieldSExtract(_5067, 24u, 8u));
            uint _5132 = (((((((((((((((0u + (spvBitfieldSExtract(_4030, 0u, 8u) * spvBitfieldSExtract(_4216, 0u, 8u))) + (spvBitfieldSExtract(_4030, 8u, 8u) * spvBitfieldSExtract(_4216, 8u, 8u))) + (spvBitfieldSExtract(_4030, 16u, 8u) * spvBitfieldSExtract(_4216, 16u, 8u))) + (spvBitfieldSExtract(_4030, 24u, 8u) * spvBitfieldSExtract(_4216, 24u, 8u))) + (spvBitfieldSExtract(_4036, 0u, 8u) * spvBitfieldSExtract(_4500, 0u, 8u))) + (spvBitfieldSExtract(_4036, 8u, 8u) * spvBitfieldSExtract(_4500, 8u, 8u))) + (spvBitfieldSExtract(_4036, 16u, 8u) * spvBitfieldSExtract(_4500, 16u, 8u))) + (spvBitfieldSExtract(_4036, 24u, 8u) * spvBitfieldSExtract(_4500, 24u, 8u))) + (spvBitfieldSExtract(_4042, 0u, 8u) * spvBitfieldSExtract(_4784, 0u, 8u))) + (spvBitfieldSExtract(_4042, 8u, 8u) * spvBitfieldSExtract(_4784, 8u, 8u))) + (spvBitfieldSExtract(_4042, 16u, 8u) * spvBitfieldSExtract(_4784, 16u, 8u))) + (spvBitfieldSExtract(_4042, 24u, 8u) * spvBitfieldSExtract(_4784, 24u, 8u))) + (spvBitfieldSExtract(_4048, 0u, 8u) * spvBitfieldSExtract(_5068, 0u, 8u))) + (spvBitfieldSExtract(_4048, 8u, 8u) * spvBitfieldSExtract(_5068, 8u, 8u))) + (spvBitfieldSExtract(_4048, 16u, 8u) * spvBitfieldSExtract(_5068, 16u, 8u))) + (spvBitfieldSExtract(_4048, 24u, 8u) * spvBitfieldSExtract(_5068, 24u, 8u));
            uint4 _5136 = asuint(_37_m0[14u]);
            uint _5137 = _5136.x;
            uint _5138 = _5136.y;
            uint _5139 = _5136.z;
            uint _5140 = _5136.w;
            uint _5156 = (((((((((((((((0u + (spvBitfieldSExtract(_4030, 0u, 8u) * spvBitfieldSExtract(_4284, 0u, 8u))) + (spvBitfieldSExtract(_4030, 8u, 8u) * spvBitfieldSExtract(_4284, 8u, 8u))) + (spvBitfieldSExtract(_4030, 16u, 8u) * spvBitfieldSExtract(_4284, 16u, 8u))) + (spvBitfieldSExtract(_4030, 24u, 8u) * spvBitfieldSExtract(_4284, 24u, 8u))) + (spvBitfieldSExtract(_4036, 0u, 8u) * spvBitfieldSExtract(_4568, 0u, 8u))) + (spvBitfieldSExtract(_4036, 8u, 8u) * spvBitfieldSExtract(_4568, 8u, 8u))) + (spvBitfieldSExtract(_4036, 16u, 8u) * spvBitfieldSExtract(_4568, 16u, 8u))) + (spvBitfieldSExtract(_4036, 24u, 8u) * spvBitfieldSExtract(_4568, 24u, 8u))) + (spvBitfieldSExtract(_4042, 0u, 8u) * spvBitfieldSExtract(_4852, 0u, 8u))) + (spvBitfieldSExtract(_4042, 8u, 8u) * spvBitfieldSExtract(_4852, 8u, 8u))) + (spvBitfieldSExtract(_4042, 16u, 8u) * spvBitfieldSExtract(_4852, 16u, 8u))) + (spvBitfieldSExtract(_4042, 24u, 8u) * spvBitfieldSExtract(_4852, 24u, 8u))) + (spvBitfieldSExtract(_4048, 0u, 8u) * spvBitfieldSExtract(_5137, 0u, 8u))) + (spvBitfieldSExtract(_4048, 8u, 8u) * spvBitfieldSExtract(_5137, 8u, 8u))) + (spvBitfieldSExtract(_4048, 16u, 8u) * spvBitfieldSExtract(_5137, 16u, 8u))) + (spvBitfieldSExtract(_4048, 24u, 8u) * spvBitfieldSExtract(_5137, 24u, 8u));
            uint _5172 = (((((((((((((((0u + (spvBitfieldSExtract(_4030, 0u, 8u) * spvBitfieldSExtract(_4285, 0u, 8u))) + (spvBitfieldSExtract(_4030, 8u, 8u) * spvBitfieldSExtract(_4285, 8u, 8u))) + (spvBitfieldSExtract(_4030, 16u, 8u) * spvBitfieldSExtract(_4285, 16u, 8u))) + (spvBitfieldSExtract(_4030, 24u, 8u) * spvBitfieldSExtract(_4285, 24u, 8u))) + (spvBitfieldSExtract(_4036, 0u, 8u) * spvBitfieldSExtract(_4569, 0u, 8u))) + (spvBitfieldSExtract(_4036, 8u, 8u) * spvBitfieldSExtract(_4569, 8u, 8u))) + (spvBitfieldSExtract(_4036, 16u, 8u) * spvBitfieldSExtract(_4569, 16u, 8u))) + (spvBitfieldSExtract(_4036, 24u, 8u) * spvBitfieldSExtract(_4569, 24u, 8u))) + (spvBitfieldSExtract(_4042, 0u, 8u) * spvBitfieldSExtract(_4853, 0u, 8u))) + (spvBitfieldSExtract(_4042, 8u, 8u) * spvBitfieldSExtract(_4853, 8u, 8u))) + (spvBitfieldSExtract(_4042, 16u, 8u) * spvBitfieldSExtract(_4853, 16u, 8u))) + (spvBitfieldSExtract(_4042, 24u, 8u) * spvBitfieldSExtract(_4853, 24u, 8u))) + (spvBitfieldSExtract(_4048, 0u, 8u) * spvBitfieldSExtract(_5138, 0u, 8u))) + (spvBitfieldSExtract(_4048, 8u, 8u) * spvBitfieldSExtract(_5138, 8u, 8u))) + (spvBitfieldSExtract(_4048, 16u, 8u) * spvBitfieldSExtract(_5138, 16u, 8u))) + (spvBitfieldSExtract(_4048, 24u, 8u) * spvBitfieldSExtract(_5138, 24u, 8u));
            uint _5188 = (((((((((((((((0u + (spvBitfieldSExtract(_4030, 0u, 8u) * spvBitfieldSExtract(_4286, 0u, 8u))) + (spvBitfieldSExtract(_4030, 8u, 8u) * spvBitfieldSExtract(_4286, 8u, 8u))) + (spvBitfieldSExtract(_4030, 16u, 8u) * spvBitfieldSExtract(_4286, 16u, 8u))) + (spvBitfieldSExtract(_4030, 24u, 8u) * spvBitfieldSExtract(_4286, 24u, 8u))) + (spvBitfieldSExtract(_4036, 0u, 8u) * spvBitfieldSExtract(_4570, 0u, 8u))) + (spvBitfieldSExtract(_4036, 8u, 8u) * spvBitfieldSExtract(_4570, 8u, 8u))) + (spvBitfieldSExtract(_4036, 16u, 8u) * spvBitfieldSExtract(_4570, 16u, 8u))) + (spvBitfieldSExtract(_4036, 24u, 8u) * spvBitfieldSExtract(_4570, 24u, 8u))) + (spvBitfieldSExtract(_4042, 0u, 8u) * spvBitfieldSExtract(_4854, 0u, 8u))) + (spvBitfieldSExtract(_4042, 8u, 8u) * spvBitfieldSExtract(_4854, 8u, 8u))) + (spvBitfieldSExtract(_4042, 16u, 8u) * spvBitfieldSExtract(_4854, 16u, 8u))) + (spvBitfieldSExtract(_4042, 24u, 8u) * spvBitfieldSExtract(_4854, 24u, 8u))) + (spvBitfieldSExtract(_4048, 0u, 8u) * spvBitfieldSExtract(_5139, 0u, 8u))) + (spvBitfieldSExtract(_4048, 8u, 8u) * spvBitfieldSExtract(_5139, 8u, 8u))) + (spvBitfieldSExtract(_4048, 16u, 8u) * spvBitfieldSExtract(_5139, 16u, 8u))) + (spvBitfieldSExtract(_4048, 24u, 8u) * spvBitfieldSExtract(_5139, 24u, 8u));
            uint _5204 = (((((((((((((((0u + (spvBitfieldSExtract(_4030, 0u, 8u) * spvBitfieldSExtract(_4287, 0u, 8u))) + (spvBitfieldSExtract(_4030, 8u, 8u) * spvBitfieldSExtract(_4287, 8u, 8u))) + (spvBitfieldSExtract(_4030, 16u, 8u) * spvBitfieldSExtract(_4287, 16u, 8u))) + (spvBitfieldSExtract(_4030, 24u, 8u) * spvBitfieldSExtract(_4287, 24u, 8u))) + (spvBitfieldSExtract(_4036, 0u, 8u) * spvBitfieldSExtract(_4571, 0u, 8u))) + (spvBitfieldSExtract(_4036, 8u, 8u) * spvBitfieldSExtract(_4571, 8u, 8u))) + (spvBitfieldSExtract(_4036, 16u, 8u) * spvBitfieldSExtract(_4571, 16u, 8u))) + (spvBitfieldSExtract(_4036, 24u, 8u) * spvBitfieldSExtract(_4571, 24u, 8u))) + (spvBitfieldSExtract(_4042, 0u, 8u) * spvBitfieldSExtract(_4855, 0u, 8u))) + (spvBitfieldSExtract(_4042, 8u, 8u) * spvBitfieldSExtract(_4855, 8u, 8u))) + (spvBitfieldSExtract(_4042, 16u, 8u) * spvBitfieldSExtract(_4855, 16u, 8u))) + (spvBitfieldSExtract(_4042, 24u, 8u) * spvBitfieldSExtract(_4855, 24u, 8u))) + (spvBitfieldSExtract(_4048, 0u, 8u) * spvBitfieldSExtract(_5140, 0u, 8u))) + (spvBitfieldSExtract(_4048, 8u, 8u) * spvBitfieldSExtract(_5140, 8u, 8u))) + (spvBitfieldSExtract(_4048, 16u, 8u) * spvBitfieldSExtract(_5140, 16u, 8u))) + (spvBitfieldSExtract(_4048, 24u, 8u) * spvBitfieldSExtract(_5140, 24u, 8u));
            uint4 _5208 = asuint(_37_m0[15u]);
            uint _5209 = _5208.x;
            uint _5210 = _5208.y;
            uint _5211 = _5208.z;
            uint _5212 = _5208.w;
            uint _5228 = (((((((((((((((0u + (spvBitfieldSExtract(_4030, 0u, 8u) * spvBitfieldSExtract(_4355, 0u, 8u))) + (spvBitfieldSExtract(_4030, 8u, 8u) * spvBitfieldSExtract(_4355, 8u, 8u))) + (spvBitfieldSExtract(_4030, 16u, 8u) * spvBitfieldSExtract(_4355, 16u, 8u))) + (spvBitfieldSExtract(_4030, 24u, 8u) * spvBitfieldSExtract(_4355, 24u, 8u))) + (spvBitfieldSExtract(_4036, 0u, 8u) * spvBitfieldSExtract(_4639, 0u, 8u))) + (spvBitfieldSExtract(_4036, 8u, 8u) * spvBitfieldSExtract(_4639, 8u, 8u))) + (spvBitfieldSExtract(_4036, 16u, 8u) * spvBitfieldSExtract(_4639, 16u, 8u))) + (spvBitfieldSExtract(_4036, 24u, 8u) * spvBitfieldSExtract(_4639, 24u, 8u))) + (spvBitfieldSExtract(_4042, 0u, 8u) * spvBitfieldSExtract(_4923, 0u, 8u))) + (spvBitfieldSExtract(_4042, 8u, 8u) * spvBitfieldSExtract(_4923, 8u, 8u))) + (spvBitfieldSExtract(_4042, 16u, 8u) * spvBitfieldSExtract(_4923, 16u, 8u))) + (spvBitfieldSExtract(_4042, 24u, 8u) * spvBitfieldSExtract(_4923, 24u, 8u))) + (spvBitfieldSExtract(_4048, 0u, 8u) * spvBitfieldSExtract(_5209, 0u, 8u))) + (spvBitfieldSExtract(_4048, 8u, 8u) * spvBitfieldSExtract(_5209, 8u, 8u))) + (spvBitfieldSExtract(_4048, 16u, 8u) * spvBitfieldSExtract(_5209, 16u, 8u))) + (spvBitfieldSExtract(_4048, 24u, 8u) * spvBitfieldSExtract(_5209, 24u, 8u));
            uint _5244 = (((((((((((((((0u + (spvBitfieldSExtract(_4030, 0u, 8u) * spvBitfieldSExtract(_4356, 0u, 8u))) + (spvBitfieldSExtract(_4030, 8u, 8u) * spvBitfieldSExtract(_4356, 8u, 8u))) + (spvBitfieldSExtract(_4030, 16u, 8u) * spvBitfieldSExtract(_4356, 16u, 8u))) + (spvBitfieldSExtract(_4030, 24u, 8u) * spvBitfieldSExtract(_4356, 24u, 8u))) + (spvBitfieldSExtract(_4036, 0u, 8u) * spvBitfieldSExtract(_4640, 0u, 8u))) + (spvBitfieldSExtract(_4036, 8u, 8u) * spvBitfieldSExtract(_4640, 8u, 8u))) + (spvBitfieldSExtract(_4036, 16u, 8u) * spvBitfieldSExtract(_4640, 16u, 8u))) + (spvBitfieldSExtract(_4036, 24u, 8u) * spvBitfieldSExtract(_4640, 24u, 8u))) + (spvBitfieldSExtract(_4042, 0u, 8u) * spvBitfieldSExtract(_4924, 0u, 8u))) + (spvBitfieldSExtract(_4042, 8u, 8u) * spvBitfieldSExtract(_4924, 8u, 8u))) + (spvBitfieldSExtract(_4042, 16u, 8u) * spvBitfieldSExtract(_4924, 16u, 8u))) + (spvBitfieldSExtract(_4042, 24u, 8u) * spvBitfieldSExtract(_4924, 24u, 8u))) + (spvBitfieldSExtract(_4048, 0u, 8u) * spvBitfieldSExtract(_5210, 0u, 8u))) + (spvBitfieldSExtract(_4048, 8u, 8u) * spvBitfieldSExtract(_5210, 8u, 8u))) + (spvBitfieldSExtract(_4048, 16u, 8u) * spvBitfieldSExtract(_5210, 16u, 8u))) + (spvBitfieldSExtract(_4048, 24u, 8u) * spvBitfieldSExtract(_5210, 24u, 8u));
            uint _5260 = (((((((((((((((0u + (spvBitfieldSExtract(_4030, 0u, 8u) * spvBitfieldSExtract(_4357, 0u, 8u))) + (spvBitfieldSExtract(_4030, 8u, 8u) * spvBitfieldSExtract(_4357, 8u, 8u))) + (spvBitfieldSExtract(_4030, 16u, 8u) * spvBitfieldSExtract(_4357, 16u, 8u))) + (spvBitfieldSExtract(_4030, 24u, 8u) * spvBitfieldSExtract(_4357, 24u, 8u))) + (spvBitfieldSExtract(_4036, 0u, 8u) * spvBitfieldSExtract(_4641, 0u, 8u))) + (spvBitfieldSExtract(_4036, 8u, 8u) * spvBitfieldSExtract(_4641, 8u, 8u))) + (spvBitfieldSExtract(_4036, 16u, 8u) * spvBitfieldSExtract(_4641, 16u, 8u))) + (spvBitfieldSExtract(_4036, 24u, 8u) * spvBitfieldSExtract(_4641, 24u, 8u))) + (spvBitfieldSExtract(_4042, 0u, 8u) * spvBitfieldSExtract(_4925, 0u, 8u))) + (spvBitfieldSExtract(_4042, 8u, 8u) * spvBitfieldSExtract(_4925, 8u, 8u))) + (spvBitfieldSExtract(_4042, 16u, 8u) * spvBitfieldSExtract(_4925, 16u, 8u))) + (spvBitfieldSExtract(_4042, 24u, 8u) * spvBitfieldSExtract(_4925, 24u, 8u))) + (spvBitfieldSExtract(_4048, 0u, 8u) * spvBitfieldSExtract(_5211, 0u, 8u))) + (spvBitfieldSExtract(_4048, 8u, 8u) * spvBitfieldSExtract(_5211, 8u, 8u))) + (spvBitfieldSExtract(_4048, 16u, 8u) * spvBitfieldSExtract(_5211, 16u, 8u))) + (spvBitfieldSExtract(_4048, 24u, 8u) * spvBitfieldSExtract(_5211, 24u, 8u));
            uint _5276 = (((((((((((((((0u + (spvBitfieldSExtract(_4030, 0u, 8u) * spvBitfieldSExtract(_4358, 0u, 8u))) + (spvBitfieldSExtract(_4030, 8u, 8u) * spvBitfieldSExtract(_4358, 8u, 8u))) + (spvBitfieldSExtract(_4030, 16u, 8u) * spvBitfieldSExtract(_4358, 16u, 8u))) + (spvBitfieldSExtract(_4030, 24u, 8u) * spvBitfieldSExtract(_4358, 24u, 8u))) + (spvBitfieldSExtract(_4036, 0u, 8u) * spvBitfieldSExtract(_4642, 0u, 8u))) + (spvBitfieldSExtract(_4036, 8u, 8u) * spvBitfieldSExtract(_4642, 8u, 8u))) + (spvBitfieldSExtract(_4036, 16u, 8u) * spvBitfieldSExtract(_4642, 16u, 8u))) + (spvBitfieldSExtract(_4036, 24u, 8u) * spvBitfieldSExtract(_4642, 24u, 8u))) + (spvBitfieldSExtract(_4042, 0u, 8u) * spvBitfieldSExtract(_4926, 0u, 8u))) + (spvBitfieldSExtract(_4042, 8u, 8u) * spvBitfieldSExtract(_4926, 8u, 8u))) + (spvBitfieldSExtract(_4042, 16u, 8u) * spvBitfieldSExtract(_4926, 16u, 8u))) + (spvBitfieldSExtract(_4042, 24u, 8u) * spvBitfieldSExtract(_4926, 24u, 8u))) + (spvBitfieldSExtract(_4048, 0u, 8u) * spvBitfieldSExtract(_5212, 0u, 8u))) + (spvBitfieldSExtract(_4048, 8u, 8u) * spvBitfieldSExtract(_5212, 8u, 8u))) + (spvBitfieldSExtract(_4048, 16u, 8u) * spvBitfieldSExtract(_5212, 16u, 8u))) + (spvBitfieldSExtract(_4048, 24u, 8u) * spvBitfieldSExtract(_5212, 24u, 8u));
            uint4 _5279 = asuint(_37_m0[16u]);
            uint _5280 = _5279.x;
            uint _5281 = _5279.y;
            uint _5282 = _5279.z;
            uint _5283 = _5279.w;
            uint4 _5351 = asuint(_37_m0[17u]);
            uint _5352 = _5351.x;
            uint _5353 = _5351.y;
            uint _5354 = _5351.z;
            uint _5355 = _5351.w;
            uint4 _5423 = asuint(_37_m0[18u]);
            uint _5424 = _5423.x;
            uint _5425 = _5423.y;
            uint _5426 = _5423.z;
            uint _5427 = _5423.w;
            uint4 _5495 = asuint(_37_m0[19u]);
            uint _5496 = _5495.x;
            uint _5497 = _5495.y;
            uint _5498 = _5495.z;
            uint _5499 = _5495.w;
            uint4 _5567 = asuint(_37_m0[20u]);
            uint _5568 = _5567.x;
            uint _5569 = _5567.y;
            uint _5570 = _5567.z;
            uint _5571 = _5567.w;
            uint4 _5639 = asuint(_37_m0[21u]);
            uint _5640 = _5639.x;
            uint _5641 = _5639.y;
            uint _5642 = _5639.z;
            uint _5643 = _5639.w;
            uint4 _5711 = asuint(_37_m0[22u]);
            uint _5712 = _5711.x;
            uint _5713 = _5711.y;
            uint _5714 = _5711.z;
            uint _5715 = _5711.w;
            uint4 _5783 = asuint(_37_m0[23u]);
            uint _5784 = _5783.x;
            uint _5785 = _5783.y;
            uint _5786 = _5783.z;
            uint _5787 = _5783.w;
            uint4 _5854 = asuint(_37_m0[24u]);
            uint _5855 = _5854.x;
            uint _5856 = _5854.y;
            uint _5857 = _5854.z;
            uint _5858 = _5854.w;
            uint4 _5926 = asuint(_37_m0[25u]);
            uint _5927 = _5926.x;
            uint _5928 = _5926.y;
            uint _5929 = _5926.z;
            uint _5930 = _5926.w;
            uint4 _5998 = asuint(_37_m0[26u]);
            uint _5999 = _5998.x;
            uint _6000 = _5998.y;
            uint _6001 = _5998.z;
            uint _6002 = _5998.w;
            uint4 _6070 = asuint(_37_m0[27u]);
            uint _6071 = _6070.x;
            uint _6072 = _6070.y;
            uint _6073 = _6070.z;
            uint _6074 = _6070.w;
            uint4 _6142 = asuint(_37_m0[28u]);
            uint _6143 = _6142.x;
            uint _6144 = _6142.y;
            uint _6145 = _6142.z;
            uint _6146 = _6142.w;
            uint _6158 = ((((((((((((((_5013 + (spvBitfieldSExtract(_4054, 0u, 8u) * spvBitfieldSExtract(_5280, 0u, 8u))) + (spvBitfieldSExtract(_4054, 8u, 8u) * spvBitfieldSExtract(_5280, 8u, 8u))) + (spvBitfieldSExtract(_4054, 16u, 8u) * spvBitfieldSExtract(_5280, 16u, 8u))) + (spvBitfieldSExtract(_4054, 24u, 8u) * spvBitfieldSExtract(_5280, 24u, 8u))) + (spvBitfieldSExtract(_4060, 0u, 8u) * spvBitfieldSExtract(_5568, 0u, 8u))) + (spvBitfieldSExtract(_4060, 8u, 8u) * spvBitfieldSExtract(_5568, 8u, 8u))) + (spvBitfieldSExtract(_4060, 16u, 8u) * spvBitfieldSExtract(_5568, 16u, 8u))) + (spvBitfieldSExtract(_4060, 24u, 8u) * spvBitfieldSExtract(_5568, 24u, 8u))) + (spvBitfieldSExtract(_4066, 0u, 8u) * spvBitfieldSExtract(_5855, 0u, 8u))) + (spvBitfieldSExtract(_4066, 8u, 8u) * spvBitfieldSExtract(_5855, 8u, 8u))) + (spvBitfieldSExtract(_4066, 16u, 8u) * spvBitfieldSExtract(_5855, 16u, 8u))) + (spvBitfieldSExtract(_4066, 24u, 8u) * spvBitfieldSExtract(_5855, 24u, 8u))) + (spvBitfieldSExtract(_4072, 0u, 8u) * spvBitfieldSExtract(_6143, 0u, 8u))) + (spvBitfieldSExtract(_4072, 8u, 8u) * spvBitfieldSExtract(_6143, 8u, 8u))) + (spvBitfieldSExtract(_4072, 16u, 8u) * spvBitfieldSExtract(_6143, 16u, 8u));
            uint _6174 = ((((((((((((((_5029 + (spvBitfieldSExtract(_4054, 0u, 8u) * spvBitfieldSExtract(_5281, 0u, 8u))) + (spvBitfieldSExtract(_4054, 8u, 8u) * spvBitfieldSExtract(_5281, 8u, 8u))) + (spvBitfieldSExtract(_4054, 16u, 8u) * spvBitfieldSExtract(_5281, 16u, 8u))) + (spvBitfieldSExtract(_4054, 24u, 8u) * spvBitfieldSExtract(_5281, 24u, 8u))) + (spvBitfieldSExtract(_4060, 0u, 8u) * spvBitfieldSExtract(_5569, 0u, 8u))) + (spvBitfieldSExtract(_4060, 8u, 8u) * spvBitfieldSExtract(_5569, 8u, 8u))) + (spvBitfieldSExtract(_4060, 16u, 8u) * spvBitfieldSExtract(_5569, 16u, 8u))) + (spvBitfieldSExtract(_4060, 24u, 8u) * spvBitfieldSExtract(_5569, 24u, 8u))) + (spvBitfieldSExtract(_4066, 0u, 8u) * spvBitfieldSExtract(_5856, 0u, 8u))) + (spvBitfieldSExtract(_4066, 8u, 8u) * spvBitfieldSExtract(_5856, 8u, 8u))) + (spvBitfieldSExtract(_4066, 16u, 8u) * spvBitfieldSExtract(_5856, 16u, 8u))) + (spvBitfieldSExtract(_4066, 24u, 8u) * spvBitfieldSExtract(_5856, 24u, 8u))) + (spvBitfieldSExtract(_4072, 0u, 8u) * spvBitfieldSExtract(_6144, 0u, 8u))) + (spvBitfieldSExtract(_4072, 8u, 8u) * spvBitfieldSExtract(_6144, 8u, 8u))) + (spvBitfieldSExtract(_4072, 16u, 8u) * spvBitfieldSExtract(_6144, 16u, 8u));
            uint _6190 = ((((((((((((((_5045 + (spvBitfieldSExtract(_4054, 0u, 8u) * spvBitfieldSExtract(_5282, 0u, 8u))) + (spvBitfieldSExtract(_4054, 8u, 8u) * spvBitfieldSExtract(_5282, 8u, 8u))) + (spvBitfieldSExtract(_4054, 16u, 8u) * spvBitfieldSExtract(_5282, 16u, 8u))) + (spvBitfieldSExtract(_4054, 24u, 8u) * spvBitfieldSExtract(_5282, 24u, 8u))) + (spvBitfieldSExtract(_4060, 0u, 8u) * spvBitfieldSExtract(_5570, 0u, 8u))) + (spvBitfieldSExtract(_4060, 8u, 8u) * spvBitfieldSExtract(_5570, 8u, 8u))) + (spvBitfieldSExtract(_4060, 16u, 8u) * spvBitfieldSExtract(_5570, 16u, 8u))) + (spvBitfieldSExtract(_4060, 24u, 8u) * spvBitfieldSExtract(_5570, 24u, 8u))) + (spvBitfieldSExtract(_4066, 0u, 8u) * spvBitfieldSExtract(_5857, 0u, 8u))) + (spvBitfieldSExtract(_4066, 8u, 8u) * spvBitfieldSExtract(_5857, 8u, 8u))) + (spvBitfieldSExtract(_4066, 16u, 8u) * spvBitfieldSExtract(_5857, 16u, 8u))) + (spvBitfieldSExtract(_4066, 24u, 8u) * spvBitfieldSExtract(_5857, 24u, 8u))) + (spvBitfieldSExtract(_4072, 0u, 8u) * spvBitfieldSExtract(_6145, 0u, 8u))) + (spvBitfieldSExtract(_4072, 8u, 8u) * spvBitfieldSExtract(_6145, 8u, 8u))) + (spvBitfieldSExtract(_4072, 16u, 8u) * spvBitfieldSExtract(_6145, 16u, 8u));
            uint _6206 = ((((((((((((((_5061 + (spvBitfieldSExtract(_4054, 0u, 8u) * spvBitfieldSExtract(_5283, 0u, 8u))) + (spvBitfieldSExtract(_4054, 8u, 8u) * spvBitfieldSExtract(_5283, 8u, 8u))) + (spvBitfieldSExtract(_4054, 16u, 8u) * spvBitfieldSExtract(_5283, 16u, 8u))) + (spvBitfieldSExtract(_4054, 24u, 8u) * spvBitfieldSExtract(_5283, 24u, 8u))) + (spvBitfieldSExtract(_4060, 0u, 8u) * spvBitfieldSExtract(_5571, 0u, 8u))) + (spvBitfieldSExtract(_4060, 8u, 8u) * spvBitfieldSExtract(_5571, 8u, 8u))) + (spvBitfieldSExtract(_4060, 16u, 8u) * spvBitfieldSExtract(_5571, 16u, 8u))) + (spvBitfieldSExtract(_4060, 24u, 8u) * spvBitfieldSExtract(_5571, 24u, 8u))) + (spvBitfieldSExtract(_4066, 0u, 8u) * spvBitfieldSExtract(_5858, 0u, 8u))) + (spvBitfieldSExtract(_4066, 8u, 8u) * spvBitfieldSExtract(_5858, 8u, 8u))) + (spvBitfieldSExtract(_4066, 16u, 8u) * spvBitfieldSExtract(_5858, 16u, 8u))) + (spvBitfieldSExtract(_4066, 24u, 8u) * spvBitfieldSExtract(_5858, 24u, 8u))) + (spvBitfieldSExtract(_4072, 0u, 8u) * spvBitfieldSExtract(_6146, 0u, 8u))) + (spvBitfieldSExtract(_4072, 8u, 8u) * spvBitfieldSExtract(_6146, 8u, 8u))) + (spvBitfieldSExtract(_4072, 16u, 8u) * spvBitfieldSExtract(_6146, 16u, 8u));
            uint4 _6214 = asuint(_37_m0[29u]);
            uint _6215 = _6214.x;
            uint _6216 = _6214.y;
            uint _6217 = _6214.z;
            uint _6218 = _6214.w;
            uint _6230 = ((((((((((((((_5084 + (spvBitfieldSExtract(_4054, 0u, 8u) * spvBitfieldSExtract(_5352, 0u, 8u))) + (spvBitfieldSExtract(_4054, 8u, 8u) * spvBitfieldSExtract(_5352, 8u, 8u))) + (spvBitfieldSExtract(_4054, 16u, 8u) * spvBitfieldSExtract(_5352, 16u, 8u))) + (spvBitfieldSExtract(_4054, 24u, 8u) * spvBitfieldSExtract(_5352, 24u, 8u))) + (spvBitfieldSExtract(_4060, 0u, 8u) * spvBitfieldSExtract(_5640, 0u, 8u))) + (spvBitfieldSExtract(_4060, 8u, 8u) * spvBitfieldSExtract(_5640, 8u, 8u))) + (spvBitfieldSExtract(_4060, 16u, 8u) * spvBitfieldSExtract(_5640, 16u, 8u))) + (spvBitfieldSExtract(_4060, 24u, 8u) * spvBitfieldSExtract(_5640, 24u, 8u))) + (spvBitfieldSExtract(_4066, 0u, 8u) * spvBitfieldSExtract(_5927, 0u, 8u))) + (spvBitfieldSExtract(_4066, 8u, 8u) * spvBitfieldSExtract(_5927, 8u, 8u))) + (spvBitfieldSExtract(_4066, 16u, 8u) * spvBitfieldSExtract(_5927, 16u, 8u))) + (spvBitfieldSExtract(_4066, 24u, 8u) * spvBitfieldSExtract(_5927, 24u, 8u))) + (spvBitfieldSExtract(_4072, 0u, 8u) * spvBitfieldSExtract(_6215, 0u, 8u))) + (spvBitfieldSExtract(_4072, 8u, 8u) * spvBitfieldSExtract(_6215, 8u, 8u))) + (spvBitfieldSExtract(_4072, 16u, 8u) * spvBitfieldSExtract(_6215, 16u, 8u));
            uint _6246 = ((((((((((((((_5100 + (spvBitfieldSExtract(_4054, 0u, 8u) * spvBitfieldSExtract(_5353, 0u, 8u))) + (spvBitfieldSExtract(_4054, 8u, 8u) * spvBitfieldSExtract(_5353, 8u, 8u))) + (spvBitfieldSExtract(_4054, 16u, 8u) * spvBitfieldSExtract(_5353, 16u, 8u))) + (spvBitfieldSExtract(_4054, 24u, 8u) * spvBitfieldSExtract(_5353, 24u, 8u))) + (spvBitfieldSExtract(_4060, 0u, 8u) * spvBitfieldSExtract(_5641, 0u, 8u))) + (spvBitfieldSExtract(_4060, 8u, 8u) * spvBitfieldSExtract(_5641, 8u, 8u))) + (spvBitfieldSExtract(_4060, 16u, 8u) * spvBitfieldSExtract(_5641, 16u, 8u))) + (spvBitfieldSExtract(_4060, 24u, 8u) * spvBitfieldSExtract(_5641, 24u, 8u))) + (spvBitfieldSExtract(_4066, 0u, 8u) * spvBitfieldSExtract(_5928, 0u, 8u))) + (spvBitfieldSExtract(_4066, 8u, 8u) * spvBitfieldSExtract(_5928, 8u, 8u))) + (spvBitfieldSExtract(_4066, 16u, 8u) * spvBitfieldSExtract(_5928, 16u, 8u))) + (spvBitfieldSExtract(_4066, 24u, 8u) * spvBitfieldSExtract(_5928, 24u, 8u))) + (spvBitfieldSExtract(_4072, 0u, 8u) * spvBitfieldSExtract(_6216, 0u, 8u))) + (spvBitfieldSExtract(_4072, 8u, 8u) * spvBitfieldSExtract(_6216, 8u, 8u))) + (spvBitfieldSExtract(_4072, 16u, 8u) * spvBitfieldSExtract(_6216, 16u, 8u));
            uint _6262 = ((((((((((((((_5116 + (spvBitfieldSExtract(_4054, 0u, 8u) * spvBitfieldSExtract(_5354, 0u, 8u))) + (spvBitfieldSExtract(_4054, 8u, 8u) * spvBitfieldSExtract(_5354, 8u, 8u))) + (spvBitfieldSExtract(_4054, 16u, 8u) * spvBitfieldSExtract(_5354, 16u, 8u))) + (spvBitfieldSExtract(_4054, 24u, 8u) * spvBitfieldSExtract(_5354, 24u, 8u))) + (spvBitfieldSExtract(_4060, 0u, 8u) * spvBitfieldSExtract(_5642, 0u, 8u))) + (spvBitfieldSExtract(_4060, 8u, 8u) * spvBitfieldSExtract(_5642, 8u, 8u))) + (spvBitfieldSExtract(_4060, 16u, 8u) * spvBitfieldSExtract(_5642, 16u, 8u))) + (spvBitfieldSExtract(_4060, 24u, 8u) * spvBitfieldSExtract(_5642, 24u, 8u))) + (spvBitfieldSExtract(_4066, 0u, 8u) * spvBitfieldSExtract(_5929, 0u, 8u))) + (spvBitfieldSExtract(_4066, 8u, 8u) * spvBitfieldSExtract(_5929, 8u, 8u))) + (spvBitfieldSExtract(_4066, 16u, 8u) * spvBitfieldSExtract(_5929, 16u, 8u))) + (spvBitfieldSExtract(_4066, 24u, 8u) * spvBitfieldSExtract(_5929, 24u, 8u))) + (spvBitfieldSExtract(_4072, 0u, 8u) * spvBitfieldSExtract(_6217, 0u, 8u))) + (spvBitfieldSExtract(_4072, 8u, 8u) * spvBitfieldSExtract(_6217, 8u, 8u))) + (spvBitfieldSExtract(_4072, 16u, 8u) * spvBitfieldSExtract(_6217, 16u, 8u));
            uint _6278 = ((((((((((((((_5132 + (spvBitfieldSExtract(_4054, 0u, 8u) * spvBitfieldSExtract(_5355, 0u, 8u))) + (spvBitfieldSExtract(_4054, 8u, 8u) * spvBitfieldSExtract(_5355, 8u, 8u))) + (spvBitfieldSExtract(_4054, 16u, 8u) * spvBitfieldSExtract(_5355, 16u, 8u))) + (spvBitfieldSExtract(_4054, 24u, 8u) * spvBitfieldSExtract(_5355, 24u, 8u))) + (spvBitfieldSExtract(_4060, 0u, 8u) * spvBitfieldSExtract(_5643, 0u, 8u))) + (spvBitfieldSExtract(_4060, 8u, 8u) * spvBitfieldSExtract(_5643, 8u, 8u))) + (spvBitfieldSExtract(_4060, 16u, 8u) * spvBitfieldSExtract(_5643, 16u, 8u))) + (spvBitfieldSExtract(_4060, 24u, 8u) * spvBitfieldSExtract(_5643, 24u, 8u))) + (spvBitfieldSExtract(_4066, 0u, 8u) * spvBitfieldSExtract(_5930, 0u, 8u))) + (spvBitfieldSExtract(_4066, 8u, 8u) * spvBitfieldSExtract(_5930, 8u, 8u))) + (spvBitfieldSExtract(_4066, 16u, 8u) * spvBitfieldSExtract(_5930, 16u, 8u))) + (spvBitfieldSExtract(_4066, 24u, 8u) * spvBitfieldSExtract(_5930, 24u, 8u))) + (spvBitfieldSExtract(_4072, 0u, 8u) * spvBitfieldSExtract(_6218, 0u, 8u))) + (spvBitfieldSExtract(_4072, 8u, 8u) * spvBitfieldSExtract(_6218, 8u, 8u))) + (spvBitfieldSExtract(_4072, 16u, 8u) * spvBitfieldSExtract(_6218, 16u, 8u));
            uint4 _6285 = asuint(_37_m0[30u]);
            uint _6286 = _6285.x;
            uint _6287 = _6285.y;
            uint _6288 = _6285.z;
            uint _6289 = _6285.w;
            uint _6301 = ((((((((((((((_5156 + (spvBitfieldSExtract(_4054, 0u, 8u) * spvBitfieldSExtract(_5424, 0u, 8u))) + (spvBitfieldSExtract(_4054, 8u, 8u) * spvBitfieldSExtract(_5424, 8u, 8u))) + (spvBitfieldSExtract(_4054, 16u, 8u) * spvBitfieldSExtract(_5424, 16u, 8u))) + (spvBitfieldSExtract(_4054, 24u, 8u) * spvBitfieldSExtract(_5424, 24u, 8u))) + (spvBitfieldSExtract(_4060, 0u, 8u) * spvBitfieldSExtract(_5712, 0u, 8u))) + (spvBitfieldSExtract(_4060, 8u, 8u) * spvBitfieldSExtract(_5712, 8u, 8u))) + (spvBitfieldSExtract(_4060, 16u, 8u) * spvBitfieldSExtract(_5712, 16u, 8u))) + (spvBitfieldSExtract(_4060, 24u, 8u) * spvBitfieldSExtract(_5712, 24u, 8u))) + (spvBitfieldSExtract(_4066, 0u, 8u) * spvBitfieldSExtract(_5999, 0u, 8u))) + (spvBitfieldSExtract(_4066, 8u, 8u) * spvBitfieldSExtract(_5999, 8u, 8u))) + (spvBitfieldSExtract(_4066, 16u, 8u) * spvBitfieldSExtract(_5999, 16u, 8u))) + (spvBitfieldSExtract(_4066, 24u, 8u) * spvBitfieldSExtract(_5999, 24u, 8u))) + (spvBitfieldSExtract(_4072, 0u, 8u) * spvBitfieldSExtract(_6286, 0u, 8u))) + (spvBitfieldSExtract(_4072, 8u, 8u) * spvBitfieldSExtract(_6286, 8u, 8u))) + (spvBitfieldSExtract(_4072, 16u, 8u) * spvBitfieldSExtract(_6286, 16u, 8u));
            uint _6317 = ((((((((((((((_5172 + (spvBitfieldSExtract(_4054, 0u, 8u) * spvBitfieldSExtract(_5425, 0u, 8u))) + (spvBitfieldSExtract(_4054, 8u, 8u) * spvBitfieldSExtract(_5425, 8u, 8u))) + (spvBitfieldSExtract(_4054, 16u, 8u) * spvBitfieldSExtract(_5425, 16u, 8u))) + (spvBitfieldSExtract(_4054, 24u, 8u) * spvBitfieldSExtract(_5425, 24u, 8u))) + (spvBitfieldSExtract(_4060, 0u, 8u) * spvBitfieldSExtract(_5713, 0u, 8u))) + (spvBitfieldSExtract(_4060, 8u, 8u) * spvBitfieldSExtract(_5713, 8u, 8u))) + (spvBitfieldSExtract(_4060, 16u, 8u) * spvBitfieldSExtract(_5713, 16u, 8u))) + (spvBitfieldSExtract(_4060, 24u, 8u) * spvBitfieldSExtract(_5713, 24u, 8u))) + (spvBitfieldSExtract(_4066, 0u, 8u) * spvBitfieldSExtract(_6000, 0u, 8u))) + (spvBitfieldSExtract(_4066, 8u, 8u) * spvBitfieldSExtract(_6000, 8u, 8u))) + (spvBitfieldSExtract(_4066, 16u, 8u) * spvBitfieldSExtract(_6000, 16u, 8u))) + (spvBitfieldSExtract(_4066, 24u, 8u) * spvBitfieldSExtract(_6000, 24u, 8u))) + (spvBitfieldSExtract(_4072, 0u, 8u) * spvBitfieldSExtract(_6287, 0u, 8u))) + (spvBitfieldSExtract(_4072, 8u, 8u) * spvBitfieldSExtract(_6287, 8u, 8u))) + (spvBitfieldSExtract(_4072, 16u, 8u) * spvBitfieldSExtract(_6287, 16u, 8u));
            uint _6333 = ((((((((((((((_5188 + (spvBitfieldSExtract(_4054, 0u, 8u) * spvBitfieldSExtract(_5426, 0u, 8u))) + (spvBitfieldSExtract(_4054, 8u, 8u) * spvBitfieldSExtract(_5426, 8u, 8u))) + (spvBitfieldSExtract(_4054, 16u, 8u) * spvBitfieldSExtract(_5426, 16u, 8u))) + (spvBitfieldSExtract(_4054, 24u, 8u) * spvBitfieldSExtract(_5426, 24u, 8u))) + (spvBitfieldSExtract(_4060, 0u, 8u) * spvBitfieldSExtract(_5714, 0u, 8u))) + (spvBitfieldSExtract(_4060, 8u, 8u) * spvBitfieldSExtract(_5714, 8u, 8u))) + (spvBitfieldSExtract(_4060, 16u, 8u) * spvBitfieldSExtract(_5714, 16u, 8u))) + (spvBitfieldSExtract(_4060, 24u, 8u) * spvBitfieldSExtract(_5714, 24u, 8u))) + (spvBitfieldSExtract(_4066, 0u, 8u) * spvBitfieldSExtract(_6001, 0u, 8u))) + (spvBitfieldSExtract(_4066, 8u, 8u) * spvBitfieldSExtract(_6001, 8u, 8u))) + (spvBitfieldSExtract(_4066, 16u, 8u) * spvBitfieldSExtract(_6001, 16u, 8u))) + (spvBitfieldSExtract(_4066, 24u, 8u) * spvBitfieldSExtract(_6001, 24u, 8u))) + (spvBitfieldSExtract(_4072, 0u, 8u) * spvBitfieldSExtract(_6288, 0u, 8u))) + (spvBitfieldSExtract(_4072, 8u, 8u) * spvBitfieldSExtract(_6288, 8u, 8u))) + (spvBitfieldSExtract(_4072, 16u, 8u) * spvBitfieldSExtract(_6288, 16u, 8u));
            uint _6349 = ((((((((((((((_5204 + (spvBitfieldSExtract(_4054, 0u, 8u) * spvBitfieldSExtract(_5427, 0u, 8u))) + (spvBitfieldSExtract(_4054, 8u, 8u) * spvBitfieldSExtract(_5427, 8u, 8u))) + (spvBitfieldSExtract(_4054, 16u, 8u) * spvBitfieldSExtract(_5427, 16u, 8u))) + (spvBitfieldSExtract(_4054, 24u, 8u) * spvBitfieldSExtract(_5427, 24u, 8u))) + (spvBitfieldSExtract(_4060, 0u, 8u) * spvBitfieldSExtract(_5715, 0u, 8u))) + (spvBitfieldSExtract(_4060, 8u, 8u) * spvBitfieldSExtract(_5715, 8u, 8u))) + (spvBitfieldSExtract(_4060, 16u, 8u) * spvBitfieldSExtract(_5715, 16u, 8u))) + (spvBitfieldSExtract(_4060, 24u, 8u) * spvBitfieldSExtract(_5715, 24u, 8u))) + (spvBitfieldSExtract(_4066, 0u, 8u) * spvBitfieldSExtract(_6002, 0u, 8u))) + (spvBitfieldSExtract(_4066, 8u, 8u) * spvBitfieldSExtract(_6002, 8u, 8u))) + (spvBitfieldSExtract(_4066, 16u, 8u) * spvBitfieldSExtract(_6002, 16u, 8u))) + (spvBitfieldSExtract(_4066, 24u, 8u) * spvBitfieldSExtract(_6002, 24u, 8u))) + (spvBitfieldSExtract(_4072, 0u, 8u) * spvBitfieldSExtract(_6289, 0u, 8u))) + (spvBitfieldSExtract(_4072, 8u, 8u) * spvBitfieldSExtract(_6289, 8u, 8u))) + (spvBitfieldSExtract(_4072, 16u, 8u) * spvBitfieldSExtract(_6289, 16u, 8u));
            uint4 _6356 = asuint(_37_m0[31u]);
            uint _6357 = _6356.x;
            uint _6358 = _6356.y;
            uint _6359 = _6356.z;
            uint _6360 = _6356.w;
            uint _6372 = ((((((((((((((_5228 + (spvBitfieldSExtract(_4054, 0u, 8u) * spvBitfieldSExtract(_5496, 0u, 8u))) + (spvBitfieldSExtract(_4054, 8u, 8u) * spvBitfieldSExtract(_5496, 8u, 8u))) + (spvBitfieldSExtract(_4054, 16u, 8u) * spvBitfieldSExtract(_5496, 16u, 8u))) + (spvBitfieldSExtract(_4054, 24u, 8u) * spvBitfieldSExtract(_5496, 24u, 8u))) + (spvBitfieldSExtract(_4060, 0u, 8u) * spvBitfieldSExtract(_5784, 0u, 8u))) + (spvBitfieldSExtract(_4060, 8u, 8u) * spvBitfieldSExtract(_5784, 8u, 8u))) + (spvBitfieldSExtract(_4060, 16u, 8u) * spvBitfieldSExtract(_5784, 16u, 8u))) + (spvBitfieldSExtract(_4060, 24u, 8u) * spvBitfieldSExtract(_5784, 24u, 8u))) + (spvBitfieldSExtract(_4066, 0u, 8u) * spvBitfieldSExtract(_6071, 0u, 8u))) + (spvBitfieldSExtract(_4066, 8u, 8u) * spvBitfieldSExtract(_6071, 8u, 8u))) + (spvBitfieldSExtract(_4066, 16u, 8u) * spvBitfieldSExtract(_6071, 16u, 8u))) + (spvBitfieldSExtract(_4066, 24u, 8u) * spvBitfieldSExtract(_6071, 24u, 8u))) + (spvBitfieldSExtract(_4072, 0u, 8u) * spvBitfieldSExtract(_6357, 0u, 8u))) + (spvBitfieldSExtract(_4072, 8u, 8u) * spvBitfieldSExtract(_6357, 8u, 8u))) + (spvBitfieldSExtract(_4072, 16u, 8u) * spvBitfieldSExtract(_6357, 16u, 8u));
            uint _6388 = ((((((((((((((_5244 + (spvBitfieldSExtract(_4054, 0u, 8u) * spvBitfieldSExtract(_5497, 0u, 8u))) + (spvBitfieldSExtract(_4054, 8u, 8u) * spvBitfieldSExtract(_5497, 8u, 8u))) + (spvBitfieldSExtract(_4054, 16u, 8u) * spvBitfieldSExtract(_5497, 16u, 8u))) + (spvBitfieldSExtract(_4054, 24u, 8u) * spvBitfieldSExtract(_5497, 24u, 8u))) + (spvBitfieldSExtract(_4060, 0u, 8u) * spvBitfieldSExtract(_5785, 0u, 8u))) + (spvBitfieldSExtract(_4060, 8u, 8u) * spvBitfieldSExtract(_5785, 8u, 8u))) + (spvBitfieldSExtract(_4060, 16u, 8u) * spvBitfieldSExtract(_5785, 16u, 8u))) + (spvBitfieldSExtract(_4060, 24u, 8u) * spvBitfieldSExtract(_5785, 24u, 8u))) + (spvBitfieldSExtract(_4066, 0u, 8u) * spvBitfieldSExtract(_6072, 0u, 8u))) + (spvBitfieldSExtract(_4066, 8u, 8u) * spvBitfieldSExtract(_6072, 8u, 8u))) + (spvBitfieldSExtract(_4066, 16u, 8u) * spvBitfieldSExtract(_6072, 16u, 8u))) + (spvBitfieldSExtract(_4066, 24u, 8u) * spvBitfieldSExtract(_6072, 24u, 8u))) + (spvBitfieldSExtract(_4072, 0u, 8u) * spvBitfieldSExtract(_6358, 0u, 8u))) + (spvBitfieldSExtract(_4072, 8u, 8u) * spvBitfieldSExtract(_6358, 8u, 8u))) + (spvBitfieldSExtract(_4072, 16u, 8u) * spvBitfieldSExtract(_6358, 16u, 8u));
            uint _6404 = ((((((((((((((_5260 + (spvBitfieldSExtract(_4054, 0u, 8u) * spvBitfieldSExtract(_5498, 0u, 8u))) + (spvBitfieldSExtract(_4054, 8u, 8u) * spvBitfieldSExtract(_5498, 8u, 8u))) + (spvBitfieldSExtract(_4054, 16u, 8u) * spvBitfieldSExtract(_5498, 16u, 8u))) + (spvBitfieldSExtract(_4054, 24u, 8u) * spvBitfieldSExtract(_5498, 24u, 8u))) + (spvBitfieldSExtract(_4060, 0u, 8u) * spvBitfieldSExtract(_5786, 0u, 8u))) + (spvBitfieldSExtract(_4060, 8u, 8u) * spvBitfieldSExtract(_5786, 8u, 8u))) + (spvBitfieldSExtract(_4060, 16u, 8u) * spvBitfieldSExtract(_5786, 16u, 8u))) + (spvBitfieldSExtract(_4060, 24u, 8u) * spvBitfieldSExtract(_5786, 24u, 8u))) + (spvBitfieldSExtract(_4066, 0u, 8u) * spvBitfieldSExtract(_6073, 0u, 8u))) + (spvBitfieldSExtract(_4066, 8u, 8u) * spvBitfieldSExtract(_6073, 8u, 8u))) + (spvBitfieldSExtract(_4066, 16u, 8u) * spvBitfieldSExtract(_6073, 16u, 8u))) + (spvBitfieldSExtract(_4066, 24u, 8u) * spvBitfieldSExtract(_6073, 24u, 8u))) + (spvBitfieldSExtract(_4072, 0u, 8u) * spvBitfieldSExtract(_6359, 0u, 8u))) + (spvBitfieldSExtract(_4072, 8u, 8u) * spvBitfieldSExtract(_6359, 8u, 8u))) + (spvBitfieldSExtract(_4072, 16u, 8u) * spvBitfieldSExtract(_6359, 16u, 8u));
            uint _6420 = ((((((((((((((_5276 + (spvBitfieldSExtract(_4054, 0u, 8u) * spvBitfieldSExtract(_5499, 0u, 8u))) + (spvBitfieldSExtract(_4054, 8u, 8u) * spvBitfieldSExtract(_5499, 8u, 8u))) + (spvBitfieldSExtract(_4054, 16u, 8u) * spvBitfieldSExtract(_5499, 16u, 8u))) + (spvBitfieldSExtract(_4054, 24u, 8u) * spvBitfieldSExtract(_5499, 24u, 8u))) + (spvBitfieldSExtract(_4060, 0u, 8u) * spvBitfieldSExtract(_5787, 0u, 8u))) + (spvBitfieldSExtract(_4060, 8u, 8u) * spvBitfieldSExtract(_5787, 8u, 8u))) + (spvBitfieldSExtract(_4060, 16u, 8u) * spvBitfieldSExtract(_5787, 16u, 8u))) + (spvBitfieldSExtract(_4060, 24u, 8u) * spvBitfieldSExtract(_5787, 24u, 8u))) + (spvBitfieldSExtract(_4066, 0u, 8u) * spvBitfieldSExtract(_6074, 0u, 8u))) + (spvBitfieldSExtract(_4066, 8u, 8u) * spvBitfieldSExtract(_6074, 8u, 8u))) + (spvBitfieldSExtract(_4066, 16u, 8u) * spvBitfieldSExtract(_6074, 16u, 8u))) + (spvBitfieldSExtract(_4066, 24u, 8u) * spvBitfieldSExtract(_6074, 24u, 8u))) + (spvBitfieldSExtract(_4072, 0u, 8u) * spvBitfieldSExtract(_6360, 0u, 8u))) + (spvBitfieldSExtract(_4072, 8u, 8u) * spvBitfieldSExtract(_6360, 8u, 8u))) + (spvBitfieldSExtract(_4072, 16u, 8u) * spvBitfieldSExtract(_6360, 16u, 8u));
            uint4 _6428 = asuint(_37_m0[32u]);
            uint _6429 = _6428.x;
            uint _6430 = _6428.y;
            uint _6431 = _6428.z;
            uint _6432 = _6428.w;
            uint4 _6500 = asuint(_37_m0[33u]);
            uint _6501 = _6500.x;
            uint _6502 = _6500.y;
            uint _6503 = _6500.z;
            uint _6504 = _6500.w;
            uint4 _6572 = asuint(_37_m0[34u]);
            uint _6573 = _6572.x;
            uint _6574 = _6572.y;
            uint _6575 = _6572.z;
            uint _6576 = _6572.w;
            uint4 _6644 = asuint(_37_m0[35u]);
            uint _6645 = _6644.x;
            uint _6646 = _6644.y;
            uint _6647 = _6644.z;
            uint _6648 = _6644.w;
            uint4 _6716 = asuint(_37_m0[36u]);
            uint _6717 = _6716.x;
            uint _6718 = _6716.y;
            uint _6719 = _6716.z;
            uint _6720 = _6716.w;
            uint4 _6788 = asuint(_37_m0[37u]);
            uint _6789 = _6788.x;
            uint _6790 = _6788.y;
            uint _6791 = _6788.z;
            uint _6792 = _6788.w;
            uint4 _6860 = asuint(_37_m0[38u]);
            uint _6861 = _6860.x;
            uint _6862 = _6860.y;
            uint _6863 = _6860.z;
            uint _6864 = _6860.w;
            uint4 _6932 = asuint(_37_m0[39u]);
            uint _6933 = _6932.x;
            uint _6934 = _6932.y;
            uint _6935 = _6932.z;
            uint _6936 = _6932.w;
            uint4 _7004 = asuint(_37_m0[40u]);
            uint _7005 = _7004.x;
            uint _7006 = _7004.y;
            uint _7007 = _7004.z;
            uint _7008 = _7004.w;
            uint4 _7076 = asuint(_37_m0[41u]);
            uint _7077 = _7076.x;
            uint _7078 = _7076.y;
            uint _7079 = _7076.z;
            uint _7080 = _7076.w;
            uint4 _7148 = asuint(_37_m0[42u]);
            uint _7149 = _7148.x;
            uint _7150 = _7148.y;
            uint _7151 = _7148.z;
            uint _7152 = _7148.w;
            uint4 _7220 = asuint(_37_m0[43u]);
            uint _7221 = _7220.x;
            uint _7222 = _7220.y;
            uint _7223 = _7220.z;
            uint _7224 = _7220.w;
            uint4 _7292 = asuint(_37_m0[44u]);
            uint _7293 = _7292.x;
            uint _7294 = _7292.y;
            uint _7295 = _7292.z;
            uint _7296 = _7292.w;
            uint _7304 = ((((((((((((((_6158 + (spvBitfieldSExtract(_4072, 24u, 8u) * spvBitfieldSExtract(_6143, 24u, 8u))) + (spvBitfieldSExtract(_4078, 0u, 8u) * spvBitfieldSExtract(_6429, 0u, 8u))) + (spvBitfieldSExtract(_4078, 8u, 8u) * spvBitfieldSExtract(_6429, 8u, 8u))) + (spvBitfieldSExtract(_4078, 16u, 8u) * spvBitfieldSExtract(_6429, 16u, 8u))) + (spvBitfieldSExtract(_4078, 24u, 8u) * spvBitfieldSExtract(_6429, 24u, 8u))) + (spvBitfieldSExtract(_4084, 0u, 8u) * spvBitfieldSExtract(_6717, 0u, 8u))) + (spvBitfieldSExtract(_4084, 8u, 8u) * spvBitfieldSExtract(_6717, 8u, 8u))) + (spvBitfieldSExtract(_4084, 16u, 8u) * spvBitfieldSExtract(_6717, 16u, 8u))) + (spvBitfieldSExtract(_4084, 24u, 8u) * spvBitfieldSExtract(_6717, 24u, 8u))) + (spvBitfieldSExtract(_4090, 0u, 8u) * spvBitfieldSExtract(_7005, 0u, 8u))) + (spvBitfieldSExtract(_4090, 8u, 8u) * spvBitfieldSExtract(_7005, 8u, 8u))) + (spvBitfieldSExtract(_4090, 16u, 8u) * spvBitfieldSExtract(_7005, 16u, 8u))) + (spvBitfieldSExtract(_4090, 24u, 8u) * spvBitfieldSExtract(_7005, 24u, 8u))) + (spvBitfieldSExtract(_4096, 0u, 8u) * spvBitfieldSExtract(_7293, 0u, 8u))) + (spvBitfieldSExtract(_4096, 8u, 8u) * spvBitfieldSExtract(_7293, 8u, 8u));
            uint _7320 = ((((((((((((((_6174 + (spvBitfieldSExtract(_4072, 24u, 8u) * spvBitfieldSExtract(_6144, 24u, 8u))) + (spvBitfieldSExtract(_4078, 0u, 8u) * spvBitfieldSExtract(_6430, 0u, 8u))) + (spvBitfieldSExtract(_4078, 8u, 8u) * spvBitfieldSExtract(_6430, 8u, 8u))) + (spvBitfieldSExtract(_4078, 16u, 8u) * spvBitfieldSExtract(_6430, 16u, 8u))) + (spvBitfieldSExtract(_4078, 24u, 8u) * spvBitfieldSExtract(_6430, 24u, 8u))) + (spvBitfieldSExtract(_4084, 0u, 8u) * spvBitfieldSExtract(_6718, 0u, 8u))) + (spvBitfieldSExtract(_4084, 8u, 8u) * spvBitfieldSExtract(_6718, 8u, 8u))) + (spvBitfieldSExtract(_4084, 16u, 8u) * spvBitfieldSExtract(_6718, 16u, 8u))) + (spvBitfieldSExtract(_4084, 24u, 8u) * spvBitfieldSExtract(_6718, 24u, 8u))) + (spvBitfieldSExtract(_4090, 0u, 8u) * spvBitfieldSExtract(_7006, 0u, 8u))) + (spvBitfieldSExtract(_4090, 8u, 8u) * spvBitfieldSExtract(_7006, 8u, 8u))) + (spvBitfieldSExtract(_4090, 16u, 8u) * spvBitfieldSExtract(_7006, 16u, 8u))) + (spvBitfieldSExtract(_4090, 24u, 8u) * spvBitfieldSExtract(_7006, 24u, 8u))) + (spvBitfieldSExtract(_4096, 0u, 8u) * spvBitfieldSExtract(_7294, 0u, 8u))) + (spvBitfieldSExtract(_4096, 8u, 8u) * spvBitfieldSExtract(_7294, 8u, 8u));
            uint _7336 = ((((((((((((((_6190 + (spvBitfieldSExtract(_4072, 24u, 8u) * spvBitfieldSExtract(_6145, 24u, 8u))) + (spvBitfieldSExtract(_4078, 0u, 8u) * spvBitfieldSExtract(_6431, 0u, 8u))) + (spvBitfieldSExtract(_4078, 8u, 8u) * spvBitfieldSExtract(_6431, 8u, 8u))) + (spvBitfieldSExtract(_4078, 16u, 8u) * spvBitfieldSExtract(_6431, 16u, 8u))) + (spvBitfieldSExtract(_4078, 24u, 8u) * spvBitfieldSExtract(_6431, 24u, 8u))) + (spvBitfieldSExtract(_4084, 0u, 8u) * spvBitfieldSExtract(_6719, 0u, 8u))) + (spvBitfieldSExtract(_4084, 8u, 8u) * spvBitfieldSExtract(_6719, 8u, 8u))) + (spvBitfieldSExtract(_4084, 16u, 8u) * spvBitfieldSExtract(_6719, 16u, 8u))) + (spvBitfieldSExtract(_4084, 24u, 8u) * spvBitfieldSExtract(_6719, 24u, 8u))) + (spvBitfieldSExtract(_4090, 0u, 8u) * spvBitfieldSExtract(_7007, 0u, 8u))) + (spvBitfieldSExtract(_4090, 8u, 8u) * spvBitfieldSExtract(_7007, 8u, 8u))) + (spvBitfieldSExtract(_4090, 16u, 8u) * spvBitfieldSExtract(_7007, 16u, 8u))) + (spvBitfieldSExtract(_4090, 24u, 8u) * spvBitfieldSExtract(_7007, 24u, 8u))) + (spvBitfieldSExtract(_4096, 0u, 8u) * spvBitfieldSExtract(_7295, 0u, 8u))) + (spvBitfieldSExtract(_4096, 8u, 8u) * spvBitfieldSExtract(_7295, 8u, 8u));
            uint _7352 = ((((((((((((((_6206 + (spvBitfieldSExtract(_4072, 24u, 8u) * spvBitfieldSExtract(_6146, 24u, 8u))) + (spvBitfieldSExtract(_4078, 0u, 8u) * spvBitfieldSExtract(_6432, 0u, 8u))) + (spvBitfieldSExtract(_4078, 8u, 8u) * spvBitfieldSExtract(_6432, 8u, 8u))) + (spvBitfieldSExtract(_4078, 16u, 8u) * spvBitfieldSExtract(_6432, 16u, 8u))) + (spvBitfieldSExtract(_4078, 24u, 8u) * spvBitfieldSExtract(_6432, 24u, 8u))) + (spvBitfieldSExtract(_4084, 0u, 8u) * spvBitfieldSExtract(_6720, 0u, 8u))) + (spvBitfieldSExtract(_4084, 8u, 8u) * spvBitfieldSExtract(_6720, 8u, 8u))) + (spvBitfieldSExtract(_4084, 16u, 8u) * spvBitfieldSExtract(_6720, 16u, 8u))) + (spvBitfieldSExtract(_4084, 24u, 8u) * spvBitfieldSExtract(_6720, 24u, 8u))) + (spvBitfieldSExtract(_4090, 0u, 8u) * spvBitfieldSExtract(_7008, 0u, 8u))) + (spvBitfieldSExtract(_4090, 8u, 8u) * spvBitfieldSExtract(_7008, 8u, 8u))) + (spvBitfieldSExtract(_4090, 16u, 8u) * spvBitfieldSExtract(_7008, 16u, 8u))) + (spvBitfieldSExtract(_4090, 24u, 8u) * spvBitfieldSExtract(_7008, 24u, 8u))) + (spvBitfieldSExtract(_4096, 0u, 8u) * spvBitfieldSExtract(_7296, 0u, 8u))) + (spvBitfieldSExtract(_4096, 8u, 8u) * spvBitfieldSExtract(_7296, 8u, 8u));
            uint4 _7364 = asuint(_37_m0[45u]);
            uint _7365 = _7364.x;
            uint _7366 = _7364.y;
            uint _7367 = _7364.z;
            uint _7368 = _7364.w;
            uint _7376 = ((((((((((((((_6230 + (spvBitfieldSExtract(_4072, 24u, 8u) * spvBitfieldSExtract(_6215, 24u, 8u))) + (spvBitfieldSExtract(_4078, 0u, 8u) * spvBitfieldSExtract(_6501, 0u, 8u))) + (spvBitfieldSExtract(_4078, 8u, 8u) * spvBitfieldSExtract(_6501, 8u, 8u))) + (spvBitfieldSExtract(_4078, 16u, 8u) * spvBitfieldSExtract(_6501, 16u, 8u))) + (spvBitfieldSExtract(_4078, 24u, 8u) * spvBitfieldSExtract(_6501, 24u, 8u))) + (spvBitfieldSExtract(_4084, 0u, 8u) * spvBitfieldSExtract(_6789, 0u, 8u))) + (spvBitfieldSExtract(_4084, 8u, 8u) * spvBitfieldSExtract(_6789, 8u, 8u))) + (spvBitfieldSExtract(_4084, 16u, 8u) * spvBitfieldSExtract(_6789, 16u, 8u))) + (spvBitfieldSExtract(_4084, 24u, 8u) * spvBitfieldSExtract(_6789, 24u, 8u))) + (spvBitfieldSExtract(_4090, 0u, 8u) * spvBitfieldSExtract(_7077, 0u, 8u))) + (spvBitfieldSExtract(_4090, 8u, 8u) * spvBitfieldSExtract(_7077, 8u, 8u))) + (spvBitfieldSExtract(_4090, 16u, 8u) * spvBitfieldSExtract(_7077, 16u, 8u))) + (spvBitfieldSExtract(_4090, 24u, 8u) * spvBitfieldSExtract(_7077, 24u, 8u))) + (spvBitfieldSExtract(_4096, 0u, 8u) * spvBitfieldSExtract(_7365, 0u, 8u))) + (spvBitfieldSExtract(_4096, 8u, 8u) * spvBitfieldSExtract(_7365, 8u, 8u));
            uint _7392 = ((((((((((((((_6246 + (spvBitfieldSExtract(_4072, 24u, 8u) * spvBitfieldSExtract(_6216, 24u, 8u))) + (spvBitfieldSExtract(_4078, 0u, 8u) * spvBitfieldSExtract(_6502, 0u, 8u))) + (spvBitfieldSExtract(_4078, 8u, 8u) * spvBitfieldSExtract(_6502, 8u, 8u))) + (spvBitfieldSExtract(_4078, 16u, 8u) * spvBitfieldSExtract(_6502, 16u, 8u))) + (spvBitfieldSExtract(_4078, 24u, 8u) * spvBitfieldSExtract(_6502, 24u, 8u))) + (spvBitfieldSExtract(_4084, 0u, 8u) * spvBitfieldSExtract(_6790, 0u, 8u))) + (spvBitfieldSExtract(_4084, 8u, 8u) * spvBitfieldSExtract(_6790, 8u, 8u))) + (spvBitfieldSExtract(_4084, 16u, 8u) * spvBitfieldSExtract(_6790, 16u, 8u))) + (spvBitfieldSExtract(_4084, 24u, 8u) * spvBitfieldSExtract(_6790, 24u, 8u))) + (spvBitfieldSExtract(_4090, 0u, 8u) * spvBitfieldSExtract(_7078, 0u, 8u))) + (spvBitfieldSExtract(_4090, 8u, 8u) * spvBitfieldSExtract(_7078, 8u, 8u))) + (spvBitfieldSExtract(_4090, 16u, 8u) * spvBitfieldSExtract(_7078, 16u, 8u))) + (spvBitfieldSExtract(_4090, 24u, 8u) * spvBitfieldSExtract(_7078, 24u, 8u))) + (spvBitfieldSExtract(_4096, 0u, 8u) * spvBitfieldSExtract(_7366, 0u, 8u))) + (spvBitfieldSExtract(_4096, 8u, 8u) * spvBitfieldSExtract(_7366, 8u, 8u));
            uint _7408 = ((((((((((((((_6262 + (spvBitfieldSExtract(_4072, 24u, 8u) * spvBitfieldSExtract(_6217, 24u, 8u))) + (spvBitfieldSExtract(_4078, 0u, 8u) * spvBitfieldSExtract(_6503, 0u, 8u))) + (spvBitfieldSExtract(_4078, 8u, 8u) * spvBitfieldSExtract(_6503, 8u, 8u))) + (spvBitfieldSExtract(_4078, 16u, 8u) * spvBitfieldSExtract(_6503, 16u, 8u))) + (spvBitfieldSExtract(_4078, 24u, 8u) * spvBitfieldSExtract(_6503, 24u, 8u))) + (spvBitfieldSExtract(_4084, 0u, 8u) * spvBitfieldSExtract(_6791, 0u, 8u))) + (spvBitfieldSExtract(_4084, 8u, 8u) * spvBitfieldSExtract(_6791, 8u, 8u))) + (spvBitfieldSExtract(_4084, 16u, 8u) * spvBitfieldSExtract(_6791, 16u, 8u))) + (spvBitfieldSExtract(_4084, 24u, 8u) * spvBitfieldSExtract(_6791, 24u, 8u))) + (spvBitfieldSExtract(_4090, 0u, 8u) * spvBitfieldSExtract(_7079, 0u, 8u))) + (spvBitfieldSExtract(_4090, 8u, 8u) * spvBitfieldSExtract(_7079, 8u, 8u))) + (spvBitfieldSExtract(_4090, 16u, 8u) * spvBitfieldSExtract(_7079, 16u, 8u))) + (spvBitfieldSExtract(_4090, 24u, 8u) * spvBitfieldSExtract(_7079, 24u, 8u))) + (spvBitfieldSExtract(_4096, 0u, 8u) * spvBitfieldSExtract(_7367, 0u, 8u))) + (spvBitfieldSExtract(_4096, 8u, 8u) * spvBitfieldSExtract(_7367, 8u, 8u));
            uint _7424 = ((((((((((((((_6278 + (spvBitfieldSExtract(_4072, 24u, 8u) * spvBitfieldSExtract(_6218, 24u, 8u))) + (spvBitfieldSExtract(_4078, 0u, 8u) * spvBitfieldSExtract(_6504, 0u, 8u))) + (spvBitfieldSExtract(_4078, 8u, 8u) * spvBitfieldSExtract(_6504, 8u, 8u))) + (spvBitfieldSExtract(_4078, 16u, 8u) * spvBitfieldSExtract(_6504, 16u, 8u))) + (spvBitfieldSExtract(_4078, 24u, 8u) * spvBitfieldSExtract(_6504, 24u, 8u))) + (spvBitfieldSExtract(_4084, 0u, 8u) * spvBitfieldSExtract(_6792, 0u, 8u))) + (spvBitfieldSExtract(_4084, 8u, 8u) * spvBitfieldSExtract(_6792, 8u, 8u))) + (spvBitfieldSExtract(_4084, 16u, 8u) * spvBitfieldSExtract(_6792, 16u, 8u))) + (spvBitfieldSExtract(_4084, 24u, 8u) * spvBitfieldSExtract(_6792, 24u, 8u))) + (spvBitfieldSExtract(_4090, 0u, 8u) * spvBitfieldSExtract(_7080, 0u, 8u))) + (spvBitfieldSExtract(_4090, 8u, 8u) * spvBitfieldSExtract(_7080, 8u, 8u))) + (spvBitfieldSExtract(_4090, 16u, 8u) * spvBitfieldSExtract(_7080, 16u, 8u))) + (spvBitfieldSExtract(_4090, 24u, 8u) * spvBitfieldSExtract(_7080, 24u, 8u))) + (spvBitfieldSExtract(_4096, 0u, 8u) * spvBitfieldSExtract(_7368, 0u, 8u))) + (spvBitfieldSExtract(_4096, 8u, 8u) * spvBitfieldSExtract(_7368, 8u, 8u));
            uint4 _7436 = asuint(_37_m0[46u]);
            uint _7437 = _7436.x;
            uint _7438 = _7436.y;
            uint _7439 = _7436.z;
            uint _7440 = _7436.w;
            uint _7448 = ((((((((((((((_6301 + (spvBitfieldSExtract(_4072, 24u, 8u) * spvBitfieldSExtract(_6286, 24u, 8u))) + (spvBitfieldSExtract(_4078, 0u, 8u) * spvBitfieldSExtract(_6573, 0u, 8u))) + (spvBitfieldSExtract(_4078, 8u, 8u) * spvBitfieldSExtract(_6573, 8u, 8u))) + (spvBitfieldSExtract(_4078, 16u, 8u) * spvBitfieldSExtract(_6573, 16u, 8u))) + (spvBitfieldSExtract(_4078, 24u, 8u) * spvBitfieldSExtract(_6573, 24u, 8u))) + (spvBitfieldSExtract(_4084, 0u, 8u) * spvBitfieldSExtract(_6861, 0u, 8u))) + (spvBitfieldSExtract(_4084, 8u, 8u) * spvBitfieldSExtract(_6861, 8u, 8u))) + (spvBitfieldSExtract(_4084, 16u, 8u) * spvBitfieldSExtract(_6861, 16u, 8u))) + (spvBitfieldSExtract(_4084, 24u, 8u) * spvBitfieldSExtract(_6861, 24u, 8u))) + (spvBitfieldSExtract(_4090, 0u, 8u) * spvBitfieldSExtract(_7149, 0u, 8u))) + (spvBitfieldSExtract(_4090, 8u, 8u) * spvBitfieldSExtract(_7149, 8u, 8u))) + (spvBitfieldSExtract(_4090, 16u, 8u) * spvBitfieldSExtract(_7149, 16u, 8u))) + (spvBitfieldSExtract(_4090, 24u, 8u) * spvBitfieldSExtract(_7149, 24u, 8u))) + (spvBitfieldSExtract(_4096, 0u, 8u) * spvBitfieldSExtract(_7437, 0u, 8u))) + (spvBitfieldSExtract(_4096, 8u, 8u) * spvBitfieldSExtract(_7437, 8u, 8u));
            uint _7464 = ((((((((((((((_6317 + (spvBitfieldSExtract(_4072, 24u, 8u) * spvBitfieldSExtract(_6287, 24u, 8u))) + (spvBitfieldSExtract(_4078, 0u, 8u) * spvBitfieldSExtract(_6574, 0u, 8u))) + (spvBitfieldSExtract(_4078, 8u, 8u) * spvBitfieldSExtract(_6574, 8u, 8u))) + (spvBitfieldSExtract(_4078, 16u, 8u) * spvBitfieldSExtract(_6574, 16u, 8u))) + (spvBitfieldSExtract(_4078, 24u, 8u) * spvBitfieldSExtract(_6574, 24u, 8u))) + (spvBitfieldSExtract(_4084, 0u, 8u) * spvBitfieldSExtract(_6862, 0u, 8u))) + (spvBitfieldSExtract(_4084, 8u, 8u) * spvBitfieldSExtract(_6862, 8u, 8u))) + (spvBitfieldSExtract(_4084, 16u, 8u) * spvBitfieldSExtract(_6862, 16u, 8u))) + (spvBitfieldSExtract(_4084, 24u, 8u) * spvBitfieldSExtract(_6862, 24u, 8u))) + (spvBitfieldSExtract(_4090, 0u, 8u) * spvBitfieldSExtract(_7150, 0u, 8u))) + (spvBitfieldSExtract(_4090, 8u, 8u) * spvBitfieldSExtract(_7150, 8u, 8u))) + (spvBitfieldSExtract(_4090, 16u, 8u) * spvBitfieldSExtract(_7150, 16u, 8u))) + (spvBitfieldSExtract(_4090, 24u, 8u) * spvBitfieldSExtract(_7150, 24u, 8u))) + (spvBitfieldSExtract(_4096, 0u, 8u) * spvBitfieldSExtract(_7438, 0u, 8u))) + (spvBitfieldSExtract(_4096, 8u, 8u) * spvBitfieldSExtract(_7438, 8u, 8u));
            uint _7480 = ((((((((((((((_6333 + (spvBitfieldSExtract(_4072, 24u, 8u) * spvBitfieldSExtract(_6288, 24u, 8u))) + (spvBitfieldSExtract(_4078, 0u, 8u) * spvBitfieldSExtract(_6575, 0u, 8u))) + (spvBitfieldSExtract(_4078, 8u, 8u) * spvBitfieldSExtract(_6575, 8u, 8u))) + (spvBitfieldSExtract(_4078, 16u, 8u) * spvBitfieldSExtract(_6575, 16u, 8u))) + (spvBitfieldSExtract(_4078, 24u, 8u) * spvBitfieldSExtract(_6575, 24u, 8u))) + (spvBitfieldSExtract(_4084, 0u, 8u) * spvBitfieldSExtract(_6863, 0u, 8u))) + (spvBitfieldSExtract(_4084, 8u, 8u) * spvBitfieldSExtract(_6863, 8u, 8u))) + (spvBitfieldSExtract(_4084, 16u, 8u) * spvBitfieldSExtract(_6863, 16u, 8u))) + (spvBitfieldSExtract(_4084, 24u, 8u) * spvBitfieldSExtract(_6863, 24u, 8u))) + (spvBitfieldSExtract(_4090, 0u, 8u) * spvBitfieldSExtract(_7151, 0u, 8u))) + (spvBitfieldSExtract(_4090, 8u, 8u) * spvBitfieldSExtract(_7151, 8u, 8u))) + (spvBitfieldSExtract(_4090, 16u, 8u) * spvBitfieldSExtract(_7151, 16u, 8u))) + (spvBitfieldSExtract(_4090, 24u, 8u) * spvBitfieldSExtract(_7151, 24u, 8u))) + (spvBitfieldSExtract(_4096, 0u, 8u) * spvBitfieldSExtract(_7439, 0u, 8u))) + (spvBitfieldSExtract(_4096, 8u, 8u) * spvBitfieldSExtract(_7439, 8u, 8u));
            uint _7496 = ((((((((((((((_6349 + (spvBitfieldSExtract(_4072, 24u, 8u) * spvBitfieldSExtract(_6289, 24u, 8u))) + (spvBitfieldSExtract(_4078, 0u, 8u) * spvBitfieldSExtract(_6576, 0u, 8u))) + (spvBitfieldSExtract(_4078, 8u, 8u) * spvBitfieldSExtract(_6576, 8u, 8u))) + (spvBitfieldSExtract(_4078, 16u, 8u) * spvBitfieldSExtract(_6576, 16u, 8u))) + (spvBitfieldSExtract(_4078, 24u, 8u) * spvBitfieldSExtract(_6576, 24u, 8u))) + (spvBitfieldSExtract(_4084, 0u, 8u) * spvBitfieldSExtract(_6864, 0u, 8u))) + (spvBitfieldSExtract(_4084, 8u, 8u) * spvBitfieldSExtract(_6864, 8u, 8u))) + (spvBitfieldSExtract(_4084, 16u, 8u) * spvBitfieldSExtract(_6864, 16u, 8u))) + (spvBitfieldSExtract(_4084, 24u, 8u) * spvBitfieldSExtract(_6864, 24u, 8u))) + (spvBitfieldSExtract(_4090, 0u, 8u) * spvBitfieldSExtract(_7152, 0u, 8u))) + (spvBitfieldSExtract(_4090, 8u, 8u) * spvBitfieldSExtract(_7152, 8u, 8u))) + (spvBitfieldSExtract(_4090, 16u, 8u) * spvBitfieldSExtract(_7152, 16u, 8u))) + (spvBitfieldSExtract(_4090, 24u, 8u) * spvBitfieldSExtract(_7152, 24u, 8u))) + (spvBitfieldSExtract(_4096, 0u, 8u) * spvBitfieldSExtract(_7440, 0u, 8u))) + (spvBitfieldSExtract(_4096, 8u, 8u) * spvBitfieldSExtract(_7440, 8u, 8u));
            uint4 _7508 = asuint(_37_m0[47u]);
            uint _7509 = _7508.x;
            uint _7510 = _7508.y;
            uint _7511 = _7508.z;
            uint _7512 = _7508.w;
            uint _7520 = ((((((((((((((_6372 + (spvBitfieldSExtract(_4072, 24u, 8u) * spvBitfieldSExtract(_6357, 24u, 8u))) + (spvBitfieldSExtract(_4078, 0u, 8u) * spvBitfieldSExtract(_6645, 0u, 8u))) + (spvBitfieldSExtract(_4078, 8u, 8u) * spvBitfieldSExtract(_6645, 8u, 8u))) + (spvBitfieldSExtract(_4078, 16u, 8u) * spvBitfieldSExtract(_6645, 16u, 8u))) + (spvBitfieldSExtract(_4078, 24u, 8u) * spvBitfieldSExtract(_6645, 24u, 8u))) + (spvBitfieldSExtract(_4084, 0u, 8u) * spvBitfieldSExtract(_6933, 0u, 8u))) + (spvBitfieldSExtract(_4084, 8u, 8u) * spvBitfieldSExtract(_6933, 8u, 8u))) + (spvBitfieldSExtract(_4084, 16u, 8u) * spvBitfieldSExtract(_6933, 16u, 8u))) + (spvBitfieldSExtract(_4084, 24u, 8u) * spvBitfieldSExtract(_6933, 24u, 8u))) + (spvBitfieldSExtract(_4090, 0u, 8u) * spvBitfieldSExtract(_7221, 0u, 8u))) + (spvBitfieldSExtract(_4090, 8u, 8u) * spvBitfieldSExtract(_7221, 8u, 8u))) + (spvBitfieldSExtract(_4090, 16u, 8u) * spvBitfieldSExtract(_7221, 16u, 8u))) + (spvBitfieldSExtract(_4090, 24u, 8u) * spvBitfieldSExtract(_7221, 24u, 8u))) + (spvBitfieldSExtract(_4096, 0u, 8u) * spvBitfieldSExtract(_7509, 0u, 8u))) + (spvBitfieldSExtract(_4096, 8u, 8u) * spvBitfieldSExtract(_7509, 8u, 8u));
            uint _7536 = ((((((((((((((_6388 + (spvBitfieldSExtract(_4072, 24u, 8u) * spvBitfieldSExtract(_6358, 24u, 8u))) + (spvBitfieldSExtract(_4078, 0u, 8u) * spvBitfieldSExtract(_6646, 0u, 8u))) + (spvBitfieldSExtract(_4078, 8u, 8u) * spvBitfieldSExtract(_6646, 8u, 8u))) + (spvBitfieldSExtract(_4078, 16u, 8u) * spvBitfieldSExtract(_6646, 16u, 8u))) + (spvBitfieldSExtract(_4078, 24u, 8u) * spvBitfieldSExtract(_6646, 24u, 8u))) + (spvBitfieldSExtract(_4084, 0u, 8u) * spvBitfieldSExtract(_6934, 0u, 8u))) + (spvBitfieldSExtract(_4084, 8u, 8u) * spvBitfieldSExtract(_6934, 8u, 8u))) + (spvBitfieldSExtract(_4084, 16u, 8u) * spvBitfieldSExtract(_6934, 16u, 8u))) + (spvBitfieldSExtract(_4084, 24u, 8u) * spvBitfieldSExtract(_6934, 24u, 8u))) + (spvBitfieldSExtract(_4090, 0u, 8u) * spvBitfieldSExtract(_7222, 0u, 8u))) + (spvBitfieldSExtract(_4090, 8u, 8u) * spvBitfieldSExtract(_7222, 8u, 8u))) + (spvBitfieldSExtract(_4090, 16u, 8u) * spvBitfieldSExtract(_7222, 16u, 8u))) + (spvBitfieldSExtract(_4090, 24u, 8u) * spvBitfieldSExtract(_7222, 24u, 8u))) + (spvBitfieldSExtract(_4096, 0u, 8u) * spvBitfieldSExtract(_7510, 0u, 8u))) + (spvBitfieldSExtract(_4096, 8u, 8u) * spvBitfieldSExtract(_7510, 8u, 8u));
            uint _7552 = ((((((((((((((_6404 + (spvBitfieldSExtract(_4072, 24u, 8u) * spvBitfieldSExtract(_6359, 24u, 8u))) + (spvBitfieldSExtract(_4078, 0u, 8u) * spvBitfieldSExtract(_6647, 0u, 8u))) + (spvBitfieldSExtract(_4078, 8u, 8u) * spvBitfieldSExtract(_6647, 8u, 8u))) + (spvBitfieldSExtract(_4078, 16u, 8u) * spvBitfieldSExtract(_6647, 16u, 8u))) + (spvBitfieldSExtract(_4078, 24u, 8u) * spvBitfieldSExtract(_6647, 24u, 8u))) + (spvBitfieldSExtract(_4084, 0u, 8u) * spvBitfieldSExtract(_6935, 0u, 8u))) + (spvBitfieldSExtract(_4084, 8u, 8u) * spvBitfieldSExtract(_6935, 8u, 8u))) + (spvBitfieldSExtract(_4084, 16u, 8u) * spvBitfieldSExtract(_6935, 16u, 8u))) + (spvBitfieldSExtract(_4084, 24u, 8u) * spvBitfieldSExtract(_6935, 24u, 8u))) + (spvBitfieldSExtract(_4090, 0u, 8u) * spvBitfieldSExtract(_7223, 0u, 8u))) + (spvBitfieldSExtract(_4090, 8u, 8u) * spvBitfieldSExtract(_7223, 8u, 8u))) + (spvBitfieldSExtract(_4090, 16u, 8u) * spvBitfieldSExtract(_7223, 16u, 8u))) + (spvBitfieldSExtract(_4090, 24u, 8u) * spvBitfieldSExtract(_7223, 24u, 8u))) + (spvBitfieldSExtract(_4096, 0u, 8u) * spvBitfieldSExtract(_7511, 0u, 8u))) + (spvBitfieldSExtract(_4096, 8u, 8u) * spvBitfieldSExtract(_7511, 8u, 8u));
            uint _7568 = ((((((((((((((_6420 + (spvBitfieldSExtract(_4072, 24u, 8u) * spvBitfieldSExtract(_6360, 24u, 8u))) + (spvBitfieldSExtract(_4078, 0u, 8u) * spvBitfieldSExtract(_6648, 0u, 8u))) + (spvBitfieldSExtract(_4078, 8u, 8u) * spvBitfieldSExtract(_6648, 8u, 8u))) + (spvBitfieldSExtract(_4078, 16u, 8u) * spvBitfieldSExtract(_6648, 16u, 8u))) + (spvBitfieldSExtract(_4078, 24u, 8u) * spvBitfieldSExtract(_6648, 24u, 8u))) + (spvBitfieldSExtract(_4084, 0u, 8u) * spvBitfieldSExtract(_6936, 0u, 8u))) + (spvBitfieldSExtract(_4084, 8u, 8u) * spvBitfieldSExtract(_6936, 8u, 8u))) + (spvBitfieldSExtract(_4084, 16u, 8u) * spvBitfieldSExtract(_6936, 16u, 8u))) + (spvBitfieldSExtract(_4084, 24u, 8u) * spvBitfieldSExtract(_6936, 24u, 8u))) + (spvBitfieldSExtract(_4090, 0u, 8u) * spvBitfieldSExtract(_7224, 0u, 8u))) + (spvBitfieldSExtract(_4090, 8u, 8u) * spvBitfieldSExtract(_7224, 8u, 8u))) + (spvBitfieldSExtract(_4090, 16u, 8u) * spvBitfieldSExtract(_7224, 16u, 8u))) + (spvBitfieldSExtract(_4090, 24u, 8u) * spvBitfieldSExtract(_7224, 24u, 8u))) + (spvBitfieldSExtract(_4096, 0u, 8u) * spvBitfieldSExtract(_7512, 0u, 8u))) + (spvBitfieldSExtract(_4096, 8u, 8u) * spvBitfieldSExtract(_7512, 8u, 8u));
            uint4 _7580 = asuint(_37_m0[48u]);
            uint _7581 = _7580.x;
            uint _7582 = _7580.y;
            uint _7583 = _7580.z;
            uint _7584 = _7580.w;
            uint4 _7652 = asuint(_37_m0[49u]);
            uint _7653 = _7652.x;
            uint _7654 = _7652.y;
            uint _7655 = _7652.z;
            uint _7656 = _7652.w;
            uint4 _7724 = asuint(_37_m0[50u]);
            uint _7725 = _7724.x;
            uint _7726 = _7724.y;
            uint _7727 = _7724.z;
            uint _7728 = _7724.w;
            uint4 _7796 = asuint(_37_m0[51u]);
            uint _7797 = _7796.x;
            uint _7798 = _7796.y;
            uint _7799 = _7796.z;
            uint _7800 = _7796.w;
            uint4 _7868 = asuint(_37_m0[52u]);
            uint _7869 = _7868.x;
            uint _7870 = _7868.y;
            uint _7871 = _7868.z;
            uint _7872 = _7868.w;
            uint4 _7940 = asuint(_37_m0[53u]);
            uint _7941 = _7940.x;
            uint _7942 = _7940.y;
            uint _7943 = _7940.z;
            uint _7944 = _7940.w;
            uint4 _8012 = asuint(_37_m0[54u]);
            uint _8013 = _8012.x;
            uint _8014 = _8012.y;
            uint _8015 = _8012.z;
            uint _8016 = _8012.w;
            uint4 _8084 = asuint(_37_m0[55u]);
            uint _8085 = _8084.x;
            uint _8086 = _8084.y;
            uint _8087 = _8084.z;
            uint _8088 = _8084.w;
            uint4 _8156 = asuint(_37_m0[56u]);
            uint _8157 = _8156.x;
            uint _8158 = _8156.y;
            uint _8159 = _8156.z;
            uint _8160 = _8156.w;
            uint4 _8228 = asuint(_37_m0[57u]);
            uint _8229 = _8228.x;
            uint _8230 = _8228.y;
            uint _8231 = _8228.z;
            uint _8232 = _8228.w;
            uint4 _8300 = asuint(_37_m0[58u]);
            uint _8301 = _8300.x;
            uint _8302 = _8300.y;
            uint _8303 = _8300.z;
            uint _8304 = _8300.w;
            uint4 _8372 = asuint(_37_m0[59u]);
            uint _8373 = _8372.x;
            uint _8374 = _8372.y;
            uint _8375 = _8372.z;
            uint _8376 = _8372.w;
            uint4 _8444 = asuint(_37_m0[60u]);
            uint _8445 = _8444.x;
            uint _8446 = _8444.y;
            uint _8447 = _8444.z;
            uint _8448 = _8444.w;
            uint _8452 = ((((((((((((((_7304 + (spvBitfieldSExtract(_4096, 16u, 8u) * spvBitfieldSExtract(_7293, 16u, 8u))) + (spvBitfieldSExtract(_4096, 24u, 8u) * spvBitfieldSExtract(_7293, 24u, 8u))) + (spvBitfieldSExtract(_4102, 0u, 8u) * spvBitfieldSExtract(_7581, 0u, 8u))) + (spvBitfieldSExtract(_4102, 8u, 8u) * spvBitfieldSExtract(_7581, 8u, 8u))) + (spvBitfieldSExtract(_4102, 16u, 8u) * spvBitfieldSExtract(_7581, 16u, 8u))) + (spvBitfieldSExtract(_4102, 24u, 8u) * spvBitfieldSExtract(_7581, 24u, 8u))) + (spvBitfieldSExtract(_4108, 0u, 8u) * spvBitfieldSExtract(_7869, 0u, 8u))) + (spvBitfieldSExtract(_4108, 8u, 8u) * spvBitfieldSExtract(_7869, 8u, 8u))) + (spvBitfieldSExtract(_4108, 16u, 8u) * spvBitfieldSExtract(_7869, 16u, 8u))) + (spvBitfieldSExtract(_4108, 24u, 8u) * spvBitfieldSExtract(_7869, 24u, 8u))) + (spvBitfieldSExtract(_4114, 0u, 8u) * spvBitfieldSExtract(_8157, 0u, 8u))) + (spvBitfieldSExtract(_4114, 8u, 8u) * spvBitfieldSExtract(_8157, 8u, 8u))) + (spvBitfieldSExtract(_4114, 16u, 8u) * spvBitfieldSExtract(_8157, 16u, 8u))) + (spvBitfieldSExtract(_4114, 24u, 8u) * spvBitfieldSExtract(_8157, 24u, 8u))) + (spvBitfieldSExtract(_4120, 0u, 8u) * spvBitfieldSExtract(_8445, 0u, 8u));
            uint _8468 = ((((((((((((((_7320 + (spvBitfieldSExtract(_4096, 16u, 8u) * spvBitfieldSExtract(_7294, 16u, 8u))) + (spvBitfieldSExtract(_4096, 24u, 8u) * spvBitfieldSExtract(_7294, 24u, 8u))) + (spvBitfieldSExtract(_4102, 0u, 8u) * spvBitfieldSExtract(_7582, 0u, 8u))) + (spvBitfieldSExtract(_4102, 8u, 8u) * spvBitfieldSExtract(_7582, 8u, 8u))) + (spvBitfieldSExtract(_4102, 16u, 8u) * spvBitfieldSExtract(_7582, 16u, 8u))) + (spvBitfieldSExtract(_4102, 24u, 8u) * spvBitfieldSExtract(_7582, 24u, 8u))) + (spvBitfieldSExtract(_4108, 0u, 8u) * spvBitfieldSExtract(_7870, 0u, 8u))) + (spvBitfieldSExtract(_4108, 8u, 8u) * spvBitfieldSExtract(_7870, 8u, 8u))) + (spvBitfieldSExtract(_4108, 16u, 8u) * spvBitfieldSExtract(_7870, 16u, 8u))) + (spvBitfieldSExtract(_4108, 24u, 8u) * spvBitfieldSExtract(_7870, 24u, 8u))) + (spvBitfieldSExtract(_4114, 0u, 8u) * spvBitfieldSExtract(_8158, 0u, 8u))) + (spvBitfieldSExtract(_4114, 8u, 8u) * spvBitfieldSExtract(_8158, 8u, 8u))) + (spvBitfieldSExtract(_4114, 16u, 8u) * spvBitfieldSExtract(_8158, 16u, 8u))) + (spvBitfieldSExtract(_4114, 24u, 8u) * spvBitfieldSExtract(_8158, 24u, 8u))) + (spvBitfieldSExtract(_4120, 0u, 8u) * spvBitfieldSExtract(_8446, 0u, 8u));
            uint _8484 = ((((((((((((((_7336 + (spvBitfieldSExtract(_4096, 16u, 8u) * spvBitfieldSExtract(_7295, 16u, 8u))) + (spvBitfieldSExtract(_4096, 24u, 8u) * spvBitfieldSExtract(_7295, 24u, 8u))) + (spvBitfieldSExtract(_4102, 0u, 8u) * spvBitfieldSExtract(_7583, 0u, 8u))) + (spvBitfieldSExtract(_4102, 8u, 8u) * spvBitfieldSExtract(_7583, 8u, 8u))) + (spvBitfieldSExtract(_4102, 16u, 8u) * spvBitfieldSExtract(_7583, 16u, 8u))) + (spvBitfieldSExtract(_4102, 24u, 8u) * spvBitfieldSExtract(_7583, 24u, 8u))) + (spvBitfieldSExtract(_4108, 0u, 8u) * spvBitfieldSExtract(_7871, 0u, 8u))) + (spvBitfieldSExtract(_4108, 8u, 8u) * spvBitfieldSExtract(_7871, 8u, 8u))) + (spvBitfieldSExtract(_4108, 16u, 8u) * spvBitfieldSExtract(_7871, 16u, 8u))) + (spvBitfieldSExtract(_4108, 24u, 8u) * spvBitfieldSExtract(_7871, 24u, 8u))) + (spvBitfieldSExtract(_4114, 0u, 8u) * spvBitfieldSExtract(_8159, 0u, 8u))) + (spvBitfieldSExtract(_4114, 8u, 8u) * spvBitfieldSExtract(_8159, 8u, 8u))) + (spvBitfieldSExtract(_4114, 16u, 8u) * spvBitfieldSExtract(_8159, 16u, 8u))) + (spvBitfieldSExtract(_4114, 24u, 8u) * spvBitfieldSExtract(_8159, 24u, 8u))) + (spvBitfieldSExtract(_4120, 0u, 8u) * spvBitfieldSExtract(_8447, 0u, 8u));
            uint _8500 = ((((((((((((((_7352 + (spvBitfieldSExtract(_4096, 16u, 8u) * spvBitfieldSExtract(_7296, 16u, 8u))) + (spvBitfieldSExtract(_4096, 24u, 8u) * spvBitfieldSExtract(_7296, 24u, 8u))) + (spvBitfieldSExtract(_4102, 0u, 8u) * spvBitfieldSExtract(_7584, 0u, 8u))) + (spvBitfieldSExtract(_4102, 8u, 8u) * spvBitfieldSExtract(_7584, 8u, 8u))) + (spvBitfieldSExtract(_4102, 16u, 8u) * spvBitfieldSExtract(_7584, 16u, 8u))) + (spvBitfieldSExtract(_4102, 24u, 8u) * spvBitfieldSExtract(_7584, 24u, 8u))) + (spvBitfieldSExtract(_4108, 0u, 8u) * spvBitfieldSExtract(_7872, 0u, 8u))) + (spvBitfieldSExtract(_4108, 8u, 8u) * spvBitfieldSExtract(_7872, 8u, 8u))) + (spvBitfieldSExtract(_4108, 16u, 8u) * spvBitfieldSExtract(_7872, 16u, 8u))) + (spvBitfieldSExtract(_4108, 24u, 8u) * spvBitfieldSExtract(_7872, 24u, 8u))) + (spvBitfieldSExtract(_4114, 0u, 8u) * spvBitfieldSExtract(_8160, 0u, 8u))) + (spvBitfieldSExtract(_4114, 8u, 8u) * spvBitfieldSExtract(_8160, 8u, 8u))) + (spvBitfieldSExtract(_4114, 16u, 8u) * spvBitfieldSExtract(_8160, 16u, 8u))) + (spvBitfieldSExtract(_4114, 24u, 8u) * spvBitfieldSExtract(_8160, 24u, 8u))) + (spvBitfieldSExtract(_4120, 0u, 8u) * spvBitfieldSExtract(_8448, 0u, 8u));
            uint4 _8516 = asuint(_37_m0[61u]);
            uint _8517 = _8516.x;
            uint _8518 = _8516.y;
            uint _8519 = _8516.z;
            uint _8520 = _8516.w;
            uint _8524 = ((((((((((((((_7376 + (spvBitfieldSExtract(_4096, 16u, 8u) * spvBitfieldSExtract(_7365, 16u, 8u))) + (spvBitfieldSExtract(_4096, 24u, 8u) * spvBitfieldSExtract(_7365, 24u, 8u))) + (spvBitfieldSExtract(_4102, 0u, 8u) * spvBitfieldSExtract(_7653, 0u, 8u))) + (spvBitfieldSExtract(_4102, 8u, 8u) * spvBitfieldSExtract(_7653, 8u, 8u))) + (spvBitfieldSExtract(_4102, 16u, 8u) * spvBitfieldSExtract(_7653, 16u, 8u))) + (spvBitfieldSExtract(_4102, 24u, 8u) * spvBitfieldSExtract(_7653, 24u, 8u))) + (spvBitfieldSExtract(_4108, 0u, 8u) * spvBitfieldSExtract(_7941, 0u, 8u))) + (spvBitfieldSExtract(_4108, 8u, 8u) * spvBitfieldSExtract(_7941, 8u, 8u))) + (spvBitfieldSExtract(_4108, 16u, 8u) * spvBitfieldSExtract(_7941, 16u, 8u))) + (spvBitfieldSExtract(_4108, 24u, 8u) * spvBitfieldSExtract(_7941, 24u, 8u))) + (spvBitfieldSExtract(_4114, 0u, 8u) * spvBitfieldSExtract(_8229, 0u, 8u))) + (spvBitfieldSExtract(_4114, 8u, 8u) * spvBitfieldSExtract(_8229, 8u, 8u))) + (spvBitfieldSExtract(_4114, 16u, 8u) * spvBitfieldSExtract(_8229, 16u, 8u))) + (spvBitfieldSExtract(_4114, 24u, 8u) * spvBitfieldSExtract(_8229, 24u, 8u))) + (spvBitfieldSExtract(_4120, 0u, 8u) * spvBitfieldSExtract(_8517, 0u, 8u));
            uint _8540 = ((((((((((((((_7392 + (spvBitfieldSExtract(_4096, 16u, 8u) * spvBitfieldSExtract(_7366, 16u, 8u))) + (spvBitfieldSExtract(_4096, 24u, 8u) * spvBitfieldSExtract(_7366, 24u, 8u))) + (spvBitfieldSExtract(_4102, 0u, 8u) * spvBitfieldSExtract(_7654, 0u, 8u))) + (spvBitfieldSExtract(_4102, 8u, 8u) * spvBitfieldSExtract(_7654, 8u, 8u))) + (spvBitfieldSExtract(_4102, 16u, 8u) * spvBitfieldSExtract(_7654, 16u, 8u))) + (spvBitfieldSExtract(_4102, 24u, 8u) * spvBitfieldSExtract(_7654, 24u, 8u))) + (spvBitfieldSExtract(_4108, 0u, 8u) * spvBitfieldSExtract(_7942, 0u, 8u))) + (spvBitfieldSExtract(_4108, 8u, 8u) * spvBitfieldSExtract(_7942, 8u, 8u))) + (spvBitfieldSExtract(_4108, 16u, 8u) * spvBitfieldSExtract(_7942, 16u, 8u))) + (spvBitfieldSExtract(_4108, 24u, 8u) * spvBitfieldSExtract(_7942, 24u, 8u))) + (spvBitfieldSExtract(_4114, 0u, 8u) * spvBitfieldSExtract(_8230, 0u, 8u))) + (spvBitfieldSExtract(_4114, 8u, 8u) * spvBitfieldSExtract(_8230, 8u, 8u))) + (spvBitfieldSExtract(_4114, 16u, 8u) * spvBitfieldSExtract(_8230, 16u, 8u))) + (spvBitfieldSExtract(_4114, 24u, 8u) * spvBitfieldSExtract(_8230, 24u, 8u))) + (spvBitfieldSExtract(_4120, 0u, 8u) * spvBitfieldSExtract(_8518, 0u, 8u));
            uint _8556 = ((((((((((((((_7408 + (spvBitfieldSExtract(_4096, 16u, 8u) * spvBitfieldSExtract(_7367, 16u, 8u))) + (spvBitfieldSExtract(_4096, 24u, 8u) * spvBitfieldSExtract(_7367, 24u, 8u))) + (spvBitfieldSExtract(_4102, 0u, 8u) * spvBitfieldSExtract(_7655, 0u, 8u))) + (spvBitfieldSExtract(_4102, 8u, 8u) * spvBitfieldSExtract(_7655, 8u, 8u))) + (spvBitfieldSExtract(_4102, 16u, 8u) * spvBitfieldSExtract(_7655, 16u, 8u))) + (spvBitfieldSExtract(_4102, 24u, 8u) * spvBitfieldSExtract(_7655, 24u, 8u))) + (spvBitfieldSExtract(_4108, 0u, 8u) * spvBitfieldSExtract(_7943, 0u, 8u))) + (spvBitfieldSExtract(_4108, 8u, 8u) * spvBitfieldSExtract(_7943, 8u, 8u))) + (spvBitfieldSExtract(_4108, 16u, 8u) * spvBitfieldSExtract(_7943, 16u, 8u))) + (spvBitfieldSExtract(_4108, 24u, 8u) * spvBitfieldSExtract(_7943, 24u, 8u))) + (spvBitfieldSExtract(_4114, 0u, 8u) * spvBitfieldSExtract(_8231, 0u, 8u))) + (spvBitfieldSExtract(_4114, 8u, 8u) * spvBitfieldSExtract(_8231, 8u, 8u))) + (spvBitfieldSExtract(_4114, 16u, 8u) * spvBitfieldSExtract(_8231, 16u, 8u))) + (spvBitfieldSExtract(_4114, 24u, 8u) * spvBitfieldSExtract(_8231, 24u, 8u))) + (spvBitfieldSExtract(_4120, 0u, 8u) * spvBitfieldSExtract(_8519, 0u, 8u));
            uint _8572 = ((((((((((((((_7424 + (spvBitfieldSExtract(_4096, 16u, 8u) * spvBitfieldSExtract(_7368, 16u, 8u))) + (spvBitfieldSExtract(_4096, 24u, 8u) * spvBitfieldSExtract(_7368, 24u, 8u))) + (spvBitfieldSExtract(_4102, 0u, 8u) * spvBitfieldSExtract(_7656, 0u, 8u))) + (spvBitfieldSExtract(_4102, 8u, 8u) * spvBitfieldSExtract(_7656, 8u, 8u))) + (spvBitfieldSExtract(_4102, 16u, 8u) * spvBitfieldSExtract(_7656, 16u, 8u))) + (spvBitfieldSExtract(_4102, 24u, 8u) * spvBitfieldSExtract(_7656, 24u, 8u))) + (spvBitfieldSExtract(_4108, 0u, 8u) * spvBitfieldSExtract(_7944, 0u, 8u))) + (spvBitfieldSExtract(_4108, 8u, 8u) * spvBitfieldSExtract(_7944, 8u, 8u))) + (spvBitfieldSExtract(_4108, 16u, 8u) * spvBitfieldSExtract(_7944, 16u, 8u))) + (spvBitfieldSExtract(_4108, 24u, 8u) * spvBitfieldSExtract(_7944, 24u, 8u))) + (spvBitfieldSExtract(_4114, 0u, 8u) * spvBitfieldSExtract(_8232, 0u, 8u))) + (spvBitfieldSExtract(_4114, 8u, 8u) * spvBitfieldSExtract(_8232, 8u, 8u))) + (spvBitfieldSExtract(_4114, 16u, 8u) * spvBitfieldSExtract(_8232, 16u, 8u))) + (spvBitfieldSExtract(_4114, 24u, 8u) * spvBitfieldSExtract(_8232, 24u, 8u))) + (spvBitfieldSExtract(_4120, 0u, 8u) * spvBitfieldSExtract(_8520, 0u, 8u));
            uint4 _8588 = asuint(_37_m0[62u]);
            uint _8589 = _8588.x;
            uint _8590 = _8588.y;
            uint _8591 = _8588.z;
            uint _8592 = _8588.w;
            uint _8596 = ((((((((((((((_7448 + (spvBitfieldSExtract(_4096, 16u, 8u) * spvBitfieldSExtract(_7437, 16u, 8u))) + (spvBitfieldSExtract(_4096, 24u, 8u) * spvBitfieldSExtract(_7437, 24u, 8u))) + (spvBitfieldSExtract(_4102, 0u, 8u) * spvBitfieldSExtract(_7725, 0u, 8u))) + (spvBitfieldSExtract(_4102, 8u, 8u) * spvBitfieldSExtract(_7725, 8u, 8u))) + (spvBitfieldSExtract(_4102, 16u, 8u) * spvBitfieldSExtract(_7725, 16u, 8u))) + (spvBitfieldSExtract(_4102, 24u, 8u) * spvBitfieldSExtract(_7725, 24u, 8u))) + (spvBitfieldSExtract(_4108, 0u, 8u) * spvBitfieldSExtract(_8013, 0u, 8u))) + (spvBitfieldSExtract(_4108, 8u, 8u) * spvBitfieldSExtract(_8013, 8u, 8u))) + (spvBitfieldSExtract(_4108, 16u, 8u) * spvBitfieldSExtract(_8013, 16u, 8u))) + (spvBitfieldSExtract(_4108, 24u, 8u) * spvBitfieldSExtract(_8013, 24u, 8u))) + (spvBitfieldSExtract(_4114, 0u, 8u) * spvBitfieldSExtract(_8301, 0u, 8u))) + (spvBitfieldSExtract(_4114, 8u, 8u) * spvBitfieldSExtract(_8301, 8u, 8u))) + (spvBitfieldSExtract(_4114, 16u, 8u) * spvBitfieldSExtract(_8301, 16u, 8u))) + (spvBitfieldSExtract(_4114, 24u, 8u) * spvBitfieldSExtract(_8301, 24u, 8u))) + (spvBitfieldSExtract(_4120, 0u, 8u) * spvBitfieldSExtract(_8589, 0u, 8u));
            uint _8612 = ((((((((((((((_7464 + (spvBitfieldSExtract(_4096, 16u, 8u) * spvBitfieldSExtract(_7438, 16u, 8u))) + (spvBitfieldSExtract(_4096, 24u, 8u) * spvBitfieldSExtract(_7438, 24u, 8u))) + (spvBitfieldSExtract(_4102, 0u, 8u) * spvBitfieldSExtract(_7726, 0u, 8u))) + (spvBitfieldSExtract(_4102, 8u, 8u) * spvBitfieldSExtract(_7726, 8u, 8u))) + (spvBitfieldSExtract(_4102, 16u, 8u) * spvBitfieldSExtract(_7726, 16u, 8u))) + (spvBitfieldSExtract(_4102, 24u, 8u) * spvBitfieldSExtract(_7726, 24u, 8u))) + (spvBitfieldSExtract(_4108, 0u, 8u) * spvBitfieldSExtract(_8014, 0u, 8u))) + (spvBitfieldSExtract(_4108, 8u, 8u) * spvBitfieldSExtract(_8014, 8u, 8u))) + (spvBitfieldSExtract(_4108, 16u, 8u) * spvBitfieldSExtract(_8014, 16u, 8u))) + (spvBitfieldSExtract(_4108, 24u, 8u) * spvBitfieldSExtract(_8014, 24u, 8u))) + (spvBitfieldSExtract(_4114, 0u, 8u) * spvBitfieldSExtract(_8302, 0u, 8u))) + (spvBitfieldSExtract(_4114, 8u, 8u) * spvBitfieldSExtract(_8302, 8u, 8u))) + (spvBitfieldSExtract(_4114, 16u, 8u) * spvBitfieldSExtract(_8302, 16u, 8u))) + (spvBitfieldSExtract(_4114, 24u, 8u) * spvBitfieldSExtract(_8302, 24u, 8u))) + (spvBitfieldSExtract(_4120, 0u, 8u) * spvBitfieldSExtract(_8590, 0u, 8u));
            uint _8628 = ((((((((((((((_7480 + (spvBitfieldSExtract(_4096, 16u, 8u) * spvBitfieldSExtract(_7439, 16u, 8u))) + (spvBitfieldSExtract(_4096, 24u, 8u) * spvBitfieldSExtract(_7439, 24u, 8u))) + (spvBitfieldSExtract(_4102, 0u, 8u) * spvBitfieldSExtract(_7727, 0u, 8u))) + (spvBitfieldSExtract(_4102, 8u, 8u) * spvBitfieldSExtract(_7727, 8u, 8u))) + (spvBitfieldSExtract(_4102, 16u, 8u) * spvBitfieldSExtract(_7727, 16u, 8u))) + (spvBitfieldSExtract(_4102, 24u, 8u) * spvBitfieldSExtract(_7727, 24u, 8u))) + (spvBitfieldSExtract(_4108, 0u, 8u) * spvBitfieldSExtract(_8015, 0u, 8u))) + (spvBitfieldSExtract(_4108, 8u, 8u) * spvBitfieldSExtract(_8015, 8u, 8u))) + (spvBitfieldSExtract(_4108, 16u, 8u) * spvBitfieldSExtract(_8015, 16u, 8u))) + (spvBitfieldSExtract(_4108, 24u, 8u) * spvBitfieldSExtract(_8015, 24u, 8u))) + (spvBitfieldSExtract(_4114, 0u, 8u) * spvBitfieldSExtract(_8303, 0u, 8u))) + (spvBitfieldSExtract(_4114, 8u, 8u) * spvBitfieldSExtract(_8303, 8u, 8u))) + (spvBitfieldSExtract(_4114, 16u, 8u) * spvBitfieldSExtract(_8303, 16u, 8u))) + (spvBitfieldSExtract(_4114, 24u, 8u) * spvBitfieldSExtract(_8303, 24u, 8u))) + (spvBitfieldSExtract(_4120, 0u, 8u) * spvBitfieldSExtract(_8591, 0u, 8u));
            uint _8644 = ((((((((((((((_7496 + (spvBitfieldSExtract(_4096, 16u, 8u) * spvBitfieldSExtract(_7440, 16u, 8u))) + (spvBitfieldSExtract(_4096, 24u, 8u) * spvBitfieldSExtract(_7440, 24u, 8u))) + (spvBitfieldSExtract(_4102, 0u, 8u) * spvBitfieldSExtract(_7728, 0u, 8u))) + (spvBitfieldSExtract(_4102, 8u, 8u) * spvBitfieldSExtract(_7728, 8u, 8u))) + (spvBitfieldSExtract(_4102, 16u, 8u) * spvBitfieldSExtract(_7728, 16u, 8u))) + (spvBitfieldSExtract(_4102, 24u, 8u) * spvBitfieldSExtract(_7728, 24u, 8u))) + (spvBitfieldSExtract(_4108, 0u, 8u) * spvBitfieldSExtract(_8016, 0u, 8u))) + (spvBitfieldSExtract(_4108, 8u, 8u) * spvBitfieldSExtract(_8016, 8u, 8u))) + (spvBitfieldSExtract(_4108, 16u, 8u) * spvBitfieldSExtract(_8016, 16u, 8u))) + (spvBitfieldSExtract(_4108, 24u, 8u) * spvBitfieldSExtract(_8016, 24u, 8u))) + (spvBitfieldSExtract(_4114, 0u, 8u) * spvBitfieldSExtract(_8304, 0u, 8u))) + (spvBitfieldSExtract(_4114, 8u, 8u) * spvBitfieldSExtract(_8304, 8u, 8u))) + (spvBitfieldSExtract(_4114, 16u, 8u) * spvBitfieldSExtract(_8304, 16u, 8u))) + (spvBitfieldSExtract(_4114, 24u, 8u) * spvBitfieldSExtract(_8304, 24u, 8u))) + (spvBitfieldSExtract(_4120, 0u, 8u) * spvBitfieldSExtract(_8592, 0u, 8u));
            uint4 _8660 = asuint(_37_m0[63u]);
            uint _8661 = _8660.x;
            uint _8662 = _8660.y;
            uint _8663 = _8660.z;
            uint _8664 = _8660.w;
            uint _8668 = ((((((((((((((_7520 + (spvBitfieldSExtract(_4096, 16u, 8u) * spvBitfieldSExtract(_7509, 16u, 8u))) + (spvBitfieldSExtract(_4096, 24u, 8u) * spvBitfieldSExtract(_7509, 24u, 8u))) + (spvBitfieldSExtract(_4102, 0u, 8u) * spvBitfieldSExtract(_7797, 0u, 8u))) + (spvBitfieldSExtract(_4102, 8u, 8u) * spvBitfieldSExtract(_7797, 8u, 8u))) + (spvBitfieldSExtract(_4102, 16u, 8u) * spvBitfieldSExtract(_7797, 16u, 8u))) + (spvBitfieldSExtract(_4102, 24u, 8u) * spvBitfieldSExtract(_7797, 24u, 8u))) + (spvBitfieldSExtract(_4108, 0u, 8u) * spvBitfieldSExtract(_8085, 0u, 8u))) + (spvBitfieldSExtract(_4108, 8u, 8u) * spvBitfieldSExtract(_8085, 8u, 8u))) + (spvBitfieldSExtract(_4108, 16u, 8u) * spvBitfieldSExtract(_8085, 16u, 8u))) + (spvBitfieldSExtract(_4108, 24u, 8u) * spvBitfieldSExtract(_8085, 24u, 8u))) + (spvBitfieldSExtract(_4114, 0u, 8u) * spvBitfieldSExtract(_8373, 0u, 8u))) + (spvBitfieldSExtract(_4114, 8u, 8u) * spvBitfieldSExtract(_8373, 8u, 8u))) + (spvBitfieldSExtract(_4114, 16u, 8u) * spvBitfieldSExtract(_8373, 16u, 8u))) + (spvBitfieldSExtract(_4114, 24u, 8u) * spvBitfieldSExtract(_8373, 24u, 8u))) + (spvBitfieldSExtract(_4120, 0u, 8u) * spvBitfieldSExtract(_8661, 0u, 8u));
            uint _8684 = ((((((((((((((_7536 + (spvBitfieldSExtract(_4096, 16u, 8u) * spvBitfieldSExtract(_7510, 16u, 8u))) + (spvBitfieldSExtract(_4096, 24u, 8u) * spvBitfieldSExtract(_7510, 24u, 8u))) + (spvBitfieldSExtract(_4102, 0u, 8u) * spvBitfieldSExtract(_7798, 0u, 8u))) + (spvBitfieldSExtract(_4102, 8u, 8u) * spvBitfieldSExtract(_7798, 8u, 8u))) + (spvBitfieldSExtract(_4102, 16u, 8u) * spvBitfieldSExtract(_7798, 16u, 8u))) + (spvBitfieldSExtract(_4102, 24u, 8u) * spvBitfieldSExtract(_7798, 24u, 8u))) + (spvBitfieldSExtract(_4108, 0u, 8u) * spvBitfieldSExtract(_8086, 0u, 8u))) + (spvBitfieldSExtract(_4108, 8u, 8u) * spvBitfieldSExtract(_8086, 8u, 8u))) + (spvBitfieldSExtract(_4108, 16u, 8u) * spvBitfieldSExtract(_8086, 16u, 8u))) + (spvBitfieldSExtract(_4108, 24u, 8u) * spvBitfieldSExtract(_8086, 24u, 8u))) + (spvBitfieldSExtract(_4114, 0u, 8u) * spvBitfieldSExtract(_8374, 0u, 8u))) + (spvBitfieldSExtract(_4114, 8u, 8u) * spvBitfieldSExtract(_8374, 8u, 8u))) + (spvBitfieldSExtract(_4114, 16u, 8u) * spvBitfieldSExtract(_8374, 16u, 8u))) + (spvBitfieldSExtract(_4114, 24u, 8u) * spvBitfieldSExtract(_8374, 24u, 8u))) + (spvBitfieldSExtract(_4120, 0u, 8u) * spvBitfieldSExtract(_8662, 0u, 8u));
            uint _8700 = ((((((((((((((_7552 + (spvBitfieldSExtract(_4096, 16u, 8u) * spvBitfieldSExtract(_7511, 16u, 8u))) + (spvBitfieldSExtract(_4096, 24u, 8u) * spvBitfieldSExtract(_7511, 24u, 8u))) + (spvBitfieldSExtract(_4102, 0u, 8u) * spvBitfieldSExtract(_7799, 0u, 8u))) + (spvBitfieldSExtract(_4102, 8u, 8u) * spvBitfieldSExtract(_7799, 8u, 8u))) + (spvBitfieldSExtract(_4102, 16u, 8u) * spvBitfieldSExtract(_7799, 16u, 8u))) + (spvBitfieldSExtract(_4102, 24u, 8u) * spvBitfieldSExtract(_7799, 24u, 8u))) + (spvBitfieldSExtract(_4108, 0u, 8u) * spvBitfieldSExtract(_8087, 0u, 8u))) + (spvBitfieldSExtract(_4108, 8u, 8u) * spvBitfieldSExtract(_8087, 8u, 8u))) + (spvBitfieldSExtract(_4108, 16u, 8u) * spvBitfieldSExtract(_8087, 16u, 8u))) + (spvBitfieldSExtract(_4108, 24u, 8u) * spvBitfieldSExtract(_8087, 24u, 8u))) + (spvBitfieldSExtract(_4114, 0u, 8u) * spvBitfieldSExtract(_8375, 0u, 8u))) + (spvBitfieldSExtract(_4114, 8u, 8u) * spvBitfieldSExtract(_8375, 8u, 8u))) + (spvBitfieldSExtract(_4114, 16u, 8u) * spvBitfieldSExtract(_8375, 16u, 8u))) + (spvBitfieldSExtract(_4114, 24u, 8u) * spvBitfieldSExtract(_8375, 24u, 8u))) + (spvBitfieldSExtract(_4120, 0u, 8u) * spvBitfieldSExtract(_8663, 0u, 8u));
            uint _8716 = ((((((((((((((_7568 + (spvBitfieldSExtract(_4096, 16u, 8u) * spvBitfieldSExtract(_7512, 16u, 8u))) + (spvBitfieldSExtract(_4096, 24u, 8u) * spvBitfieldSExtract(_7512, 24u, 8u))) + (spvBitfieldSExtract(_4102, 0u, 8u) * spvBitfieldSExtract(_7800, 0u, 8u))) + (spvBitfieldSExtract(_4102, 8u, 8u) * spvBitfieldSExtract(_7800, 8u, 8u))) + (spvBitfieldSExtract(_4102, 16u, 8u) * spvBitfieldSExtract(_7800, 16u, 8u))) + (spvBitfieldSExtract(_4102, 24u, 8u) * spvBitfieldSExtract(_7800, 24u, 8u))) + (spvBitfieldSExtract(_4108, 0u, 8u) * spvBitfieldSExtract(_8088, 0u, 8u))) + (spvBitfieldSExtract(_4108, 8u, 8u) * spvBitfieldSExtract(_8088, 8u, 8u))) + (spvBitfieldSExtract(_4108, 16u, 8u) * spvBitfieldSExtract(_8088, 16u, 8u))) + (spvBitfieldSExtract(_4108, 24u, 8u) * spvBitfieldSExtract(_8088, 24u, 8u))) + (spvBitfieldSExtract(_4114, 0u, 8u) * spvBitfieldSExtract(_8376, 0u, 8u))) + (spvBitfieldSExtract(_4114, 8u, 8u) * spvBitfieldSExtract(_8376, 8u, 8u))) + (spvBitfieldSExtract(_4114, 16u, 8u) * spvBitfieldSExtract(_8376, 16u, 8u))) + (spvBitfieldSExtract(_4114, 24u, 8u) * spvBitfieldSExtract(_8376, 24u, 8u))) + (spvBitfieldSExtract(_4120, 0u, 8u) * spvBitfieldSExtract(_8664, 0u, 8u));
            uint4 _8732 = asuint(_37_m0[64u]);
            uint _8733 = _8732.x;
            uint _8734 = _8732.y;
            uint _8735 = _8732.z;
            uint _8736 = _8732.w;
            uint4 _8804 = asuint(_37_m0[65u]);
            uint _8805 = _8804.x;
            uint _8806 = _8804.y;
            uint _8807 = _8804.z;
            uint _8808 = _8804.w;
            uint4 _8876 = asuint(_37_m0[66u]);
            uint _8877 = _8876.x;
            uint _8878 = _8876.y;
            uint _8879 = _8876.z;
            uint _8880 = _8876.w;
            uint4 _8948 = asuint(_37_m0[67u]);
            uint _8949 = _8948.x;
            uint _8950 = _8948.y;
            uint _8951 = _8948.z;
            uint _8952 = _8948.w;
            uint4 _9020 = asuint(_37_m0[68u]);
            uint _9021 = _9020.x;
            uint _9022 = _9020.y;
            uint _9023 = _9020.z;
            uint _9024 = _9020.w;
            uint4 _9092 = asuint(_37_m0[69u]);
            uint _9093 = _9092.x;
            uint _9094 = _9092.y;
            uint _9095 = _9092.z;
            uint _9096 = _9092.w;
            uint4 _9164 = asuint(_37_m0[70u]);
            uint _9165 = _9164.x;
            uint _9166 = _9164.y;
            uint _9167 = _9164.z;
            uint _9168 = _9164.w;
            uint4 _9236 = asuint(_37_m0[71u]);
            uint _9237 = _9236.x;
            uint _9238 = _9236.y;
            uint _9239 = _9236.z;
            uint _9240 = _9236.w;
            uint4 _9308 = asuint(_37_m0[72u]);
            uint _9309 = _9308.x;
            uint _9310 = _9308.y;
            uint _9311 = _9308.z;
            uint _9312 = _9308.w;
            uint _9328 = ((((((((((((((_8452 + (spvBitfieldSExtract(_4120, 8u, 8u) * spvBitfieldSExtract(_8445, 8u, 8u))) + (spvBitfieldSExtract(_4120, 16u, 8u) * spvBitfieldSExtract(_8445, 16u, 8u))) + (spvBitfieldSExtract(_4120, 24u, 8u) * spvBitfieldSExtract(_8445, 24u, 8u))) + (spvBitfieldSExtract(_4126, 0u, 8u) * spvBitfieldSExtract(_8733, 0u, 8u))) + (spvBitfieldSExtract(_4126, 8u, 8u) * spvBitfieldSExtract(_8733, 8u, 8u))) + (spvBitfieldSExtract(_4126, 16u, 8u) * spvBitfieldSExtract(_8733, 16u, 8u))) + (spvBitfieldSExtract(_4126, 24u, 8u) * spvBitfieldSExtract(_8733, 24u, 8u))) + (spvBitfieldSExtract(_4132, 0u, 8u) * spvBitfieldSExtract(_9021, 0u, 8u))) + (spvBitfieldSExtract(_4132, 8u, 8u) * spvBitfieldSExtract(_9021, 8u, 8u))) + (spvBitfieldSExtract(_4132, 16u, 8u) * spvBitfieldSExtract(_9021, 16u, 8u))) + (spvBitfieldSExtract(_4132, 24u, 8u) * spvBitfieldSExtract(_9021, 24u, 8u))) + (spvBitfieldSExtract(_4138, 0u, 8u) * spvBitfieldSExtract(_9309, 0u, 8u))) + (spvBitfieldSExtract(_4138, 8u, 8u) * spvBitfieldSExtract(_9309, 8u, 8u))) + (spvBitfieldSExtract(_4138, 16u, 8u) * spvBitfieldSExtract(_9309, 16u, 8u))) + (spvBitfieldSExtract(_4138, 24u, 8u) * spvBitfieldSExtract(_9309, 24u, 8u));
            uint _9344 = ((((((((((((((_8468 + (spvBitfieldSExtract(_4120, 8u, 8u) * spvBitfieldSExtract(_8446, 8u, 8u))) + (spvBitfieldSExtract(_4120, 16u, 8u) * spvBitfieldSExtract(_8446, 16u, 8u))) + (spvBitfieldSExtract(_4120, 24u, 8u) * spvBitfieldSExtract(_8446, 24u, 8u))) + (spvBitfieldSExtract(_4126, 0u, 8u) * spvBitfieldSExtract(_8734, 0u, 8u))) + (spvBitfieldSExtract(_4126, 8u, 8u) * spvBitfieldSExtract(_8734, 8u, 8u))) + (spvBitfieldSExtract(_4126, 16u, 8u) * spvBitfieldSExtract(_8734, 16u, 8u))) + (spvBitfieldSExtract(_4126, 24u, 8u) * spvBitfieldSExtract(_8734, 24u, 8u))) + (spvBitfieldSExtract(_4132, 0u, 8u) * spvBitfieldSExtract(_9022, 0u, 8u))) + (spvBitfieldSExtract(_4132, 8u, 8u) * spvBitfieldSExtract(_9022, 8u, 8u))) + (spvBitfieldSExtract(_4132, 16u, 8u) * spvBitfieldSExtract(_9022, 16u, 8u))) + (spvBitfieldSExtract(_4132, 24u, 8u) * spvBitfieldSExtract(_9022, 24u, 8u))) + (spvBitfieldSExtract(_4138, 0u, 8u) * spvBitfieldSExtract(_9310, 0u, 8u))) + (spvBitfieldSExtract(_4138, 8u, 8u) * spvBitfieldSExtract(_9310, 8u, 8u))) + (spvBitfieldSExtract(_4138, 16u, 8u) * spvBitfieldSExtract(_9310, 16u, 8u))) + (spvBitfieldSExtract(_4138, 24u, 8u) * spvBitfieldSExtract(_9310, 24u, 8u));
            uint _9360 = ((((((((((((((_8484 + (spvBitfieldSExtract(_4120, 8u, 8u) * spvBitfieldSExtract(_8447, 8u, 8u))) + (spvBitfieldSExtract(_4120, 16u, 8u) * spvBitfieldSExtract(_8447, 16u, 8u))) + (spvBitfieldSExtract(_4120, 24u, 8u) * spvBitfieldSExtract(_8447, 24u, 8u))) + (spvBitfieldSExtract(_4126, 0u, 8u) * spvBitfieldSExtract(_8735, 0u, 8u))) + (spvBitfieldSExtract(_4126, 8u, 8u) * spvBitfieldSExtract(_8735, 8u, 8u))) + (spvBitfieldSExtract(_4126, 16u, 8u) * spvBitfieldSExtract(_8735, 16u, 8u))) + (spvBitfieldSExtract(_4126, 24u, 8u) * spvBitfieldSExtract(_8735, 24u, 8u))) + (spvBitfieldSExtract(_4132, 0u, 8u) * spvBitfieldSExtract(_9023, 0u, 8u))) + (spvBitfieldSExtract(_4132, 8u, 8u) * spvBitfieldSExtract(_9023, 8u, 8u))) + (spvBitfieldSExtract(_4132, 16u, 8u) * spvBitfieldSExtract(_9023, 16u, 8u))) + (spvBitfieldSExtract(_4132, 24u, 8u) * spvBitfieldSExtract(_9023, 24u, 8u))) + (spvBitfieldSExtract(_4138, 0u, 8u) * spvBitfieldSExtract(_9311, 0u, 8u))) + (spvBitfieldSExtract(_4138, 8u, 8u) * spvBitfieldSExtract(_9311, 8u, 8u))) + (spvBitfieldSExtract(_4138, 16u, 8u) * spvBitfieldSExtract(_9311, 16u, 8u))) + (spvBitfieldSExtract(_4138, 24u, 8u) * spvBitfieldSExtract(_9311, 24u, 8u));
            uint _9376 = ((((((((((((((_8500 + (spvBitfieldSExtract(_4120, 8u, 8u) * spvBitfieldSExtract(_8448, 8u, 8u))) + (spvBitfieldSExtract(_4120, 16u, 8u) * spvBitfieldSExtract(_8448, 16u, 8u))) + (spvBitfieldSExtract(_4120, 24u, 8u) * spvBitfieldSExtract(_8448, 24u, 8u))) + (spvBitfieldSExtract(_4126, 0u, 8u) * spvBitfieldSExtract(_8736, 0u, 8u))) + (spvBitfieldSExtract(_4126, 8u, 8u) * spvBitfieldSExtract(_8736, 8u, 8u))) + (spvBitfieldSExtract(_4126, 16u, 8u) * spvBitfieldSExtract(_8736, 16u, 8u))) + (spvBitfieldSExtract(_4126, 24u, 8u) * spvBitfieldSExtract(_8736, 24u, 8u))) + (spvBitfieldSExtract(_4132, 0u, 8u) * spvBitfieldSExtract(_9024, 0u, 8u))) + (spvBitfieldSExtract(_4132, 8u, 8u) * spvBitfieldSExtract(_9024, 8u, 8u))) + (spvBitfieldSExtract(_4132, 16u, 8u) * spvBitfieldSExtract(_9024, 16u, 8u))) + (spvBitfieldSExtract(_4132, 24u, 8u) * spvBitfieldSExtract(_9024, 24u, 8u))) + (spvBitfieldSExtract(_4138, 0u, 8u) * spvBitfieldSExtract(_9312, 0u, 8u))) + (spvBitfieldSExtract(_4138, 8u, 8u) * spvBitfieldSExtract(_9312, 8u, 8u))) + (spvBitfieldSExtract(_4138, 16u, 8u) * spvBitfieldSExtract(_9312, 16u, 8u))) + (spvBitfieldSExtract(_4138, 24u, 8u) * spvBitfieldSExtract(_9312, 24u, 8u));
            uint4 _9380 = asuint(_37_m0[73u]);
            uint _9381 = _9380.x;
            uint _9382 = _9380.y;
            uint _9383 = _9380.z;
            uint _9384 = _9380.w;
            uint _9400 = ((((((((((((((_8524 + (spvBitfieldSExtract(_4120, 8u, 8u) * spvBitfieldSExtract(_8517, 8u, 8u))) + (spvBitfieldSExtract(_4120, 16u, 8u) * spvBitfieldSExtract(_8517, 16u, 8u))) + (spvBitfieldSExtract(_4120, 24u, 8u) * spvBitfieldSExtract(_8517, 24u, 8u))) + (spvBitfieldSExtract(_4126, 0u, 8u) * spvBitfieldSExtract(_8805, 0u, 8u))) + (spvBitfieldSExtract(_4126, 8u, 8u) * spvBitfieldSExtract(_8805, 8u, 8u))) + (spvBitfieldSExtract(_4126, 16u, 8u) * spvBitfieldSExtract(_8805, 16u, 8u))) + (spvBitfieldSExtract(_4126, 24u, 8u) * spvBitfieldSExtract(_8805, 24u, 8u))) + (spvBitfieldSExtract(_4132, 0u, 8u) * spvBitfieldSExtract(_9093, 0u, 8u))) + (spvBitfieldSExtract(_4132, 8u, 8u) * spvBitfieldSExtract(_9093, 8u, 8u))) + (spvBitfieldSExtract(_4132, 16u, 8u) * spvBitfieldSExtract(_9093, 16u, 8u))) + (spvBitfieldSExtract(_4132, 24u, 8u) * spvBitfieldSExtract(_9093, 24u, 8u))) + (spvBitfieldSExtract(_4138, 0u, 8u) * spvBitfieldSExtract(_9381, 0u, 8u))) + (spvBitfieldSExtract(_4138, 8u, 8u) * spvBitfieldSExtract(_9381, 8u, 8u))) + (spvBitfieldSExtract(_4138, 16u, 8u) * spvBitfieldSExtract(_9381, 16u, 8u))) + (spvBitfieldSExtract(_4138, 24u, 8u) * spvBitfieldSExtract(_9381, 24u, 8u));
            uint _9416 = ((((((((((((((_8540 + (spvBitfieldSExtract(_4120, 8u, 8u) * spvBitfieldSExtract(_8518, 8u, 8u))) + (spvBitfieldSExtract(_4120, 16u, 8u) * spvBitfieldSExtract(_8518, 16u, 8u))) + (spvBitfieldSExtract(_4120, 24u, 8u) * spvBitfieldSExtract(_8518, 24u, 8u))) + (spvBitfieldSExtract(_4126, 0u, 8u) * spvBitfieldSExtract(_8806, 0u, 8u))) + (spvBitfieldSExtract(_4126, 8u, 8u) * spvBitfieldSExtract(_8806, 8u, 8u))) + (spvBitfieldSExtract(_4126, 16u, 8u) * spvBitfieldSExtract(_8806, 16u, 8u))) + (spvBitfieldSExtract(_4126, 24u, 8u) * spvBitfieldSExtract(_8806, 24u, 8u))) + (spvBitfieldSExtract(_4132, 0u, 8u) * spvBitfieldSExtract(_9094, 0u, 8u))) + (spvBitfieldSExtract(_4132, 8u, 8u) * spvBitfieldSExtract(_9094, 8u, 8u))) + (spvBitfieldSExtract(_4132, 16u, 8u) * spvBitfieldSExtract(_9094, 16u, 8u))) + (spvBitfieldSExtract(_4132, 24u, 8u) * spvBitfieldSExtract(_9094, 24u, 8u))) + (spvBitfieldSExtract(_4138, 0u, 8u) * spvBitfieldSExtract(_9382, 0u, 8u))) + (spvBitfieldSExtract(_4138, 8u, 8u) * spvBitfieldSExtract(_9382, 8u, 8u))) + (spvBitfieldSExtract(_4138, 16u, 8u) * spvBitfieldSExtract(_9382, 16u, 8u))) + (spvBitfieldSExtract(_4138, 24u, 8u) * spvBitfieldSExtract(_9382, 24u, 8u));
            uint _9432 = ((((((((((((((_8556 + (spvBitfieldSExtract(_4120, 8u, 8u) * spvBitfieldSExtract(_8519, 8u, 8u))) + (spvBitfieldSExtract(_4120, 16u, 8u) * spvBitfieldSExtract(_8519, 16u, 8u))) + (spvBitfieldSExtract(_4120, 24u, 8u) * spvBitfieldSExtract(_8519, 24u, 8u))) + (spvBitfieldSExtract(_4126, 0u, 8u) * spvBitfieldSExtract(_8807, 0u, 8u))) + (spvBitfieldSExtract(_4126, 8u, 8u) * spvBitfieldSExtract(_8807, 8u, 8u))) + (spvBitfieldSExtract(_4126, 16u, 8u) * spvBitfieldSExtract(_8807, 16u, 8u))) + (spvBitfieldSExtract(_4126, 24u, 8u) * spvBitfieldSExtract(_8807, 24u, 8u))) + (spvBitfieldSExtract(_4132, 0u, 8u) * spvBitfieldSExtract(_9095, 0u, 8u))) + (spvBitfieldSExtract(_4132, 8u, 8u) * spvBitfieldSExtract(_9095, 8u, 8u))) + (spvBitfieldSExtract(_4132, 16u, 8u) * spvBitfieldSExtract(_9095, 16u, 8u))) + (spvBitfieldSExtract(_4132, 24u, 8u) * spvBitfieldSExtract(_9095, 24u, 8u))) + (spvBitfieldSExtract(_4138, 0u, 8u) * spvBitfieldSExtract(_9383, 0u, 8u))) + (spvBitfieldSExtract(_4138, 8u, 8u) * spvBitfieldSExtract(_9383, 8u, 8u))) + (spvBitfieldSExtract(_4138, 16u, 8u) * spvBitfieldSExtract(_9383, 16u, 8u))) + (spvBitfieldSExtract(_4138, 24u, 8u) * spvBitfieldSExtract(_9383, 24u, 8u));
            uint _9448 = ((((((((((((((_8572 + (spvBitfieldSExtract(_4120, 8u, 8u) * spvBitfieldSExtract(_8520, 8u, 8u))) + (spvBitfieldSExtract(_4120, 16u, 8u) * spvBitfieldSExtract(_8520, 16u, 8u))) + (spvBitfieldSExtract(_4120, 24u, 8u) * spvBitfieldSExtract(_8520, 24u, 8u))) + (spvBitfieldSExtract(_4126, 0u, 8u) * spvBitfieldSExtract(_8808, 0u, 8u))) + (spvBitfieldSExtract(_4126, 8u, 8u) * spvBitfieldSExtract(_8808, 8u, 8u))) + (spvBitfieldSExtract(_4126, 16u, 8u) * spvBitfieldSExtract(_8808, 16u, 8u))) + (spvBitfieldSExtract(_4126, 24u, 8u) * spvBitfieldSExtract(_8808, 24u, 8u))) + (spvBitfieldSExtract(_4132, 0u, 8u) * spvBitfieldSExtract(_9096, 0u, 8u))) + (spvBitfieldSExtract(_4132, 8u, 8u) * spvBitfieldSExtract(_9096, 8u, 8u))) + (spvBitfieldSExtract(_4132, 16u, 8u) * spvBitfieldSExtract(_9096, 16u, 8u))) + (spvBitfieldSExtract(_4132, 24u, 8u) * spvBitfieldSExtract(_9096, 24u, 8u))) + (spvBitfieldSExtract(_4138, 0u, 8u) * spvBitfieldSExtract(_9384, 0u, 8u))) + (spvBitfieldSExtract(_4138, 8u, 8u) * spvBitfieldSExtract(_9384, 8u, 8u))) + (spvBitfieldSExtract(_4138, 16u, 8u) * spvBitfieldSExtract(_9384, 16u, 8u))) + (spvBitfieldSExtract(_4138, 24u, 8u) * spvBitfieldSExtract(_9384, 24u, 8u));
            uint4 _9452 = asuint(_37_m0[74u]);
            uint _9453 = _9452.x;
            uint _9454 = _9452.y;
            uint _9455 = _9452.z;
            uint _9456 = _9452.w;
            uint _9472 = ((((((((((((((_8596 + (spvBitfieldSExtract(_4120, 8u, 8u) * spvBitfieldSExtract(_8589, 8u, 8u))) + (spvBitfieldSExtract(_4120, 16u, 8u) * spvBitfieldSExtract(_8589, 16u, 8u))) + (spvBitfieldSExtract(_4120, 24u, 8u) * spvBitfieldSExtract(_8589, 24u, 8u))) + (spvBitfieldSExtract(_4126, 0u, 8u) * spvBitfieldSExtract(_8877, 0u, 8u))) + (spvBitfieldSExtract(_4126, 8u, 8u) * spvBitfieldSExtract(_8877, 8u, 8u))) + (spvBitfieldSExtract(_4126, 16u, 8u) * spvBitfieldSExtract(_8877, 16u, 8u))) + (spvBitfieldSExtract(_4126, 24u, 8u) * spvBitfieldSExtract(_8877, 24u, 8u))) + (spvBitfieldSExtract(_4132, 0u, 8u) * spvBitfieldSExtract(_9165, 0u, 8u))) + (spvBitfieldSExtract(_4132, 8u, 8u) * spvBitfieldSExtract(_9165, 8u, 8u))) + (spvBitfieldSExtract(_4132, 16u, 8u) * spvBitfieldSExtract(_9165, 16u, 8u))) + (spvBitfieldSExtract(_4132, 24u, 8u) * spvBitfieldSExtract(_9165, 24u, 8u))) + (spvBitfieldSExtract(_4138, 0u, 8u) * spvBitfieldSExtract(_9453, 0u, 8u))) + (spvBitfieldSExtract(_4138, 8u, 8u) * spvBitfieldSExtract(_9453, 8u, 8u))) + (spvBitfieldSExtract(_4138, 16u, 8u) * spvBitfieldSExtract(_9453, 16u, 8u))) + (spvBitfieldSExtract(_4138, 24u, 8u) * spvBitfieldSExtract(_9453, 24u, 8u));
            uint _9488 = ((((((((((((((_8612 + (spvBitfieldSExtract(_4120, 8u, 8u) * spvBitfieldSExtract(_8590, 8u, 8u))) + (spvBitfieldSExtract(_4120, 16u, 8u) * spvBitfieldSExtract(_8590, 16u, 8u))) + (spvBitfieldSExtract(_4120, 24u, 8u) * spvBitfieldSExtract(_8590, 24u, 8u))) + (spvBitfieldSExtract(_4126, 0u, 8u) * spvBitfieldSExtract(_8878, 0u, 8u))) + (spvBitfieldSExtract(_4126, 8u, 8u) * spvBitfieldSExtract(_8878, 8u, 8u))) + (spvBitfieldSExtract(_4126, 16u, 8u) * spvBitfieldSExtract(_8878, 16u, 8u))) + (spvBitfieldSExtract(_4126, 24u, 8u) * spvBitfieldSExtract(_8878, 24u, 8u))) + (spvBitfieldSExtract(_4132, 0u, 8u) * spvBitfieldSExtract(_9166, 0u, 8u))) + (spvBitfieldSExtract(_4132, 8u, 8u) * spvBitfieldSExtract(_9166, 8u, 8u))) + (spvBitfieldSExtract(_4132, 16u, 8u) * spvBitfieldSExtract(_9166, 16u, 8u))) + (spvBitfieldSExtract(_4132, 24u, 8u) * spvBitfieldSExtract(_9166, 24u, 8u))) + (spvBitfieldSExtract(_4138, 0u, 8u) * spvBitfieldSExtract(_9454, 0u, 8u))) + (spvBitfieldSExtract(_4138, 8u, 8u) * spvBitfieldSExtract(_9454, 8u, 8u))) + (spvBitfieldSExtract(_4138, 16u, 8u) * spvBitfieldSExtract(_9454, 16u, 8u))) + (spvBitfieldSExtract(_4138, 24u, 8u) * spvBitfieldSExtract(_9454, 24u, 8u));
            uint _9504 = ((((((((((((((_8628 + (spvBitfieldSExtract(_4120, 8u, 8u) * spvBitfieldSExtract(_8591, 8u, 8u))) + (spvBitfieldSExtract(_4120, 16u, 8u) * spvBitfieldSExtract(_8591, 16u, 8u))) + (spvBitfieldSExtract(_4120, 24u, 8u) * spvBitfieldSExtract(_8591, 24u, 8u))) + (spvBitfieldSExtract(_4126, 0u, 8u) * spvBitfieldSExtract(_8879, 0u, 8u))) + (spvBitfieldSExtract(_4126, 8u, 8u) * spvBitfieldSExtract(_8879, 8u, 8u))) + (spvBitfieldSExtract(_4126, 16u, 8u) * spvBitfieldSExtract(_8879, 16u, 8u))) + (spvBitfieldSExtract(_4126, 24u, 8u) * spvBitfieldSExtract(_8879, 24u, 8u))) + (spvBitfieldSExtract(_4132, 0u, 8u) * spvBitfieldSExtract(_9167, 0u, 8u))) + (spvBitfieldSExtract(_4132, 8u, 8u) * spvBitfieldSExtract(_9167, 8u, 8u))) + (spvBitfieldSExtract(_4132, 16u, 8u) * spvBitfieldSExtract(_9167, 16u, 8u))) + (spvBitfieldSExtract(_4132, 24u, 8u) * spvBitfieldSExtract(_9167, 24u, 8u))) + (spvBitfieldSExtract(_4138, 0u, 8u) * spvBitfieldSExtract(_9455, 0u, 8u))) + (spvBitfieldSExtract(_4138, 8u, 8u) * spvBitfieldSExtract(_9455, 8u, 8u))) + (spvBitfieldSExtract(_4138, 16u, 8u) * spvBitfieldSExtract(_9455, 16u, 8u))) + (spvBitfieldSExtract(_4138, 24u, 8u) * spvBitfieldSExtract(_9455, 24u, 8u));
            uint _9520 = ((((((((((((((_8644 + (spvBitfieldSExtract(_4120, 8u, 8u) * spvBitfieldSExtract(_8592, 8u, 8u))) + (spvBitfieldSExtract(_4120, 16u, 8u) * spvBitfieldSExtract(_8592, 16u, 8u))) + (spvBitfieldSExtract(_4120, 24u, 8u) * spvBitfieldSExtract(_8592, 24u, 8u))) + (spvBitfieldSExtract(_4126, 0u, 8u) * spvBitfieldSExtract(_8880, 0u, 8u))) + (spvBitfieldSExtract(_4126, 8u, 8u) * spvBitfieldSExtract(_8880, 8u, 8u))) + (spvBitfieldSExtract(_4126, 16u, 8u) * spvBitfieldSExtract(_8880, 16u, 8u))) + (spvBitfieldSExtract(_4126, 24u, 8u) * spvBitfieldSExtract(_8880, 24u, 8u))) + (spvBitfieldSExtract(_4132, 0u, 8u) * spvBitfieldSExtract(_9168, 0u, 8u))) + (spvBitfieldSExtract(_4132, 8u, 8u) * spvBitfieldSExtract(_9168, 8u, 8u))) + (spvBitfieldSExtract(_4132, 16u, 8u) * spvBitfieldSExtract(_9168, 16u, 8u))) + (spvBitfieldSExtract(_4132, 24u, 8u) * spvBitfieldSExtract(_9168, 24u, 8u))) + (spvBitfieldSExtract(_4138, 0u, 8u) * spvBitfieldSExtract(_9456, 0u, 8u))) + (spvBitfieldSExtract(_4138, 8u, 8u) * spvBitfieldSExtract(_9456, 8u, 8u))) + (spvBitfieldSExtract(_4138, 16u, 8u) * spvBitfieldSExtract(_9456, 16u, 8u))) + (spvBitfieldSExtract(_4138, 24u, 8u) * spvBitfieldSExtract(_9456, 24u, 8u));
            uint4 _9524 = asuint(_37_m0[75u]);
            uint _9525 = _9524.x;
            uint _9526 = _9524.y;
            uint _9527 = _9524.z;
            uint _9528 = _9524.w;
            uint _9544 = ((((((((((((((_8668 + (spvBitfieldSExtract(_4120, 8u, 8u) * spvBitfieldSExtract(_8661, 8u, 8u))) + (spvBitfieldSExtract(_4120, 16u, 8u) * spvBitfieldSExtract(_8661, 16u, 8u))) + (spvBitfieldSExtract(_4120, 24u, 8u) * spvBitfieldSExtract(_8661, 24u, 8u))) + (spvBitfieldSExtract(_4126, 0u, 8u) * spvBitfieldSExtract(_8949, 0u, 8u))) + (spvBitfieldSExtract(_4126, 8u, 8u) * spvBitfieldSExtract(_8949, 8u, 8u))) + (spvBitfieldSExtract(_4126, 16u, 8u) * spvBitfieldSExtract(_8949, 16u, 8u))) + (spvBitfieldSExtract(_4126, 24u, 8u) * spvBitfieldSExtract(_8949, 24u, 8u))) + (spvBitfieldSExtract(_4132, 0u, 8u) * spvBitfieldSExtract(_9237, 0u, 8u))) + (spvBitfieldSExtract(_4132, 8u, 8u) * spvBitfieldSExtract(_9237, 8u, 8u))) + (spvBitfieldSExtract(_4132, 16u, 8u) * spvBitfieldSExtract(_9237, 16u, 8u))) + (spvBitfieldSExtract(_4132, 24u, 8u) * spvBitfieldSExtract(_9237, 24u, 8u))) + (spvBitfieldSExtract(_4138, 0u, 8u) * spvBitfieldSExtract(_9525, 0u, 8u))) + (spvBitfieldSExtract(_4138, 8u, 8u) * spvBitfieldSExtract(_9525, 8u, 8u))) + (spvBitfieldSExtract(_4138, 16u, 8u) * spvBitfieldSExtract(_9525, 16u, 8u))) + (spvBitfieldSExtract(_4138, 24u, 8u) * spvBitfieldSExtract(_9525, 24u, 8u));
            uint _9560 = ((((((((((((((_8684 + (spvBitfieldSExtract(_4120, 8u, 8u) * spvBitfieldSExtract(_8662, 8u, 8u))) + (spvBitfieldSExtract(_4120, 16u, 8u) * spvBitfieldSExtract(_8662, 16u, 8u))) + (spvBitfieldSExtract(_4120, 24u, 8u) * spvBitfieldSExtract(_8662, 24u, 8u))) + (spvBitfieldSExtract(_4126, 0u, 8u) * spvBitfieldSExtract(_8950, 0u, 8u))) + (spvBitfieldSExtract(_4126, 8u, 8u) * spvBitfieldSExtract(_8950, 8u, 8u))) + (spvBitfieldSExtract(_4126, 16u, 8u) * spvBitfieldSExtract(_8950, 16u, 8u))) + (spvBitfieldSExtract(_4126, 24u, 8u) * spvBitfieldSExtract(_8950, 24u, 8u))) + (spvBitfieldSExtract(_4132, 0u, 8u) * spvBitfieldSExtract(_9238, 0u, 8u))) + (spvBitfieldSExtract(_4132, 8u, 8u) * spvBitfieldSExtract(_9238, 8u, 8u))) + (spvBitfieldSExtract(_4132, 16u, 8u) * spvBitfieldSExtract(_9238, 16u, 8u))) + (spvBitfieldSExtract(_4132, 24u, 8u) * spvBitfieldSExtract(_9238, 24u, 8u))) + (spvBitfieldSExtract(_4138, 0u, 8u) * spvBitfieldSExtract(_9526, 0u, 8u))) + (spvBitfieldSExtract(_4138, 8u, 8u) * spvBitfieldSExtract(_9526, 8u, 8u))) + (spvBitfieldSExtract(_4138, 16u, 8u) * spvBitfieldSExtract(_9526, 16u, 8u))) + (spvBitfieldSExtract(_4138, 24u, 8u) * spvBitfieldSExtract(_9526, 24u, 8u));
            uint _9576 = ((((((((((((((_8700 + (spvBitfieldSExtract(_4120, 8u, 8u) * spvBitfieldSExtract(_8663, 8u, 8u))) + (spvBitfieldSExtract(_4120, 16u, 8u) * spvBitfieldSExtract(_8663, 16u, 8u))) + (spvBitfieldSExtract(_4120, 24u, 8u) * spvBitfieldSExtract(_8663, 24u, 8u))) + (spvBitfieldSExtract(_4126, 0u, 8u) * spvBitfieldSExtract(_8951, 0u, 8u))) + (spvBitfieldSExtract(_4126, 8u, 8u) * spvBitfieldSExtract(_8951, 8u, 8u))) + (spvBitfieldSExtract(_4126, 16u, 8u) * spvBitfieldSExtract(_8951, 16u, 8u))) + (spvBitfieldSExtract(_4126, 24u, 8u) * spvBitfieldSExtract(_8951, 24u, 8u))) + (spvBitfieldSExtract(_4132, 0u, 8u) * spvBitfieldSExtract(_9239, 0u, 8u))) + (spvBitfieldSExtract(_4132, 8u, 8u) * spvBitfieldSExtract(_9239, 8u, 8u))) + (spvBitfieldSExtract(_4132, 16u, 8u) * spvBitfieldSExtract(_9239, 16u, 8u))) + (spvBitfieldSExtract(_4132, 24u, 8u) * spvBitfieldSExtract(_9239, 24u, 8u))) + (spvBitfieldSExtract(_4138, 0u, 8u) * spvBitfieldSExtract(_9527, 0u, 8u))) + (spvBitfieldSExtract(_4138, 8u, 8u) * spvBitfieldSExtract(_9527, 8u, 8u))) + (spvBitfieldSExtract(_4138, 16u, 8u) * spvBitfieldSExtract(_9527, 16u, 8u))) + (spvBitfieldSExtract(_4138, 24u, 8u) * spvBitfieldSExtract(_9527, 24u, 8u));
            uint _9592 = ((((((((((((((_8716 + (spvBitfieldSExtract(_4120, 8u, 8u) * spvBitfieldSExtract(_8664, 8u, 8u))) + (spvBitfieldSExtract(_4120, 16u, 8u) * spvBitfieldSExtract(_8664, 16u, 8u))) + (spvBitfieldSExtract(_4120, 24u, 8u) * spvBitfieldSExtract(_8664, 24u, 8u))) + (spvBitfieldSExtract(_4126, 0u, 8u) * spvBitfieldSExtract(_8952, 0u, 8u))) + (spvBitfieldSExtract(_4126, 8u, 8u) * spvBitfieldSExtract(_8952, 8u, 8u))) + (spvBitfieldSExtract(_4126, 16u, 8u) * spvBitfieldSExtract(_8952, 16u, 8u))) + (spvBitfieldSExtract(_4126, 24u, 8u) * spvBitfieldSExtract(_8952, 24u, 8u))) + (spvBitfieldSExtract(_4132, 0u, 8u) * spvBitfieldSExtract(_9240, 0u, 8u))) + (spvBitfieldSExtract(_4132, 8u, 8u) * spvBitfieldSExtract(_9240, 8u, 8u))) + (spvBitfieldSExtract(_4132, 16u, 8u) * spvBitfieldSExtract(_9240, 16u, 8u))) + (spvBitfieldSExtract(_4132, 24u, 8u) * spvBitfieldSExtract(_9240, 24u, 8u))) + (spvBitfieldSExtract(_4138, 0u, 8u) * spvBitfieldSExtract(_9528, 0u, 8u))) + (spvBitfieldSExtract(_4138, 8u, 8u) * spvBitfieldSExtract(_9528, 8u, 8u))) + (spvBitfieldSExtract(_4138, 16u, 8u) * spvBitfieldSExtract(_9528, 16u, 8u))) + (spvBitfieldSExtract(_4138, 24u, 8u) * spvBitfieldSExtract(_9528, 24u, 8u));
            uint4 _9596 = asuint(_37_m0[76u]);
            uint _9597 = _9596.x;
            uint _9598 = _9596.y;
            uint _9599 = _9596.z;
            uint _9600 = _9596.w;
            uint4 _9669 = asuint(_37_m0[77u]);
            uint _9670 = _9669.x;
            uint _9671 = _9669.y;
            uint _9672 = _9669.z;
            uint _9673 = _9669.w;
            uint4 _9741 = asuint(_37_m0[78u]);
            uint _9742 = _9741.x;
            uint _9743 = _9741.y;
            uint _9744 = _9741.z;
            uint _9745 = _9741.w;
            uint4 _9813 = asuint(_37_m0[79u]);
            uint _9814 = _9813.x;
            uint _9815 = _9813.y;
            uint _9816 = _9813.z;
            uint _9817 = _9813.w;
            uint _9950 = uint(min(int(uint(max(int(uint(int((_42_m0[0u].x * float(int((((_9328 + (spvBitfieldSExtract(2155905152u, 0u, 8u) * spvBitfieldSExtract(_9597, 0u, 8u))) + (spvBitfieldSExtract(2155905152u, 8u, 8u) * spvBitfieldSExtract(_9597, 8u, 8u))) + (spvBitfieldSExtract(2155905152u, 16u, 8u) * spvBitfieldSExtract(_9597, 16u, 8u))) + (spvBitfieldSExtract(2155905152u, 24u, 8u) * spvBitfieldSExtract(_9597, 24u, 8u))))) + _46_m0[0u].x))), int(0u)))), int(127u)));
            uint _9951 = uint(min(int(uint(max(int(uint(int((_42_m0[0u].y * float(int((((_9344 + (spvBitfieldSExtract(2155905152u, 0u, 8u) * spvBitfieldSExtract(_9598, 0u, 8u))) + (spvBitfieldSExtract(2155905152u, 8u, 8u) * spvBitfieldSExtract(_9598, 8u, 8u))) + (spvBitfieldSExtract(2155905152u, 16u, 8u) * spvBitfieldSExtract(_9598, 16u, 8u))) + (spvBitfieldSExtract(2155905152u, 24u, 8u) * spvBitfieldSExtract(_9598, 24u, 8u))))) + _46_m0[0u].y))), int(0u)))), int(127u)));
            uint _9952 = uint(min(int(uint(max(int(uint(int((_42_m0[0u].z * float(int((((_9360 + (spvBitfieldSExtract(2155905152u, 0u, 8u) * spvBitfieldSExtract(_9599, 0u, 8u))) + (spvBitfieldSExtract(2155905152u, 8u, 8u) * spvBitfieldSExtract(_9599, 8u, 8u))) + (spvBitfieldSExtract(2155905152u, 16u, 8u) * spvBitfieldSExtract(_9599, 16u, 8u))) + (spvBitfieldSExtract(2155905152u, 24u, 8u) * spvBitfieldSExtract(_9599, 24u, 8u))))) + _46_m0[0u].z))), int(0u)))), int(127u)));
            uint _9953 = uint(min(int(uint(max(int(uint(int((_42_m0[0u].w * float(int((((_9376 + (spvBitfieldSExtract(2155905152u, 0u, 8u) * spvBitfieldSExtract(_9600, 0u, 8u))) + (spvBitfieldSExtract(2155905152u, 8u, 8u) * spvBitfieldSExtract(_9600, 8u, 8u))) + (spvBitfieldSExtract(2155905152u, 16u, 8u) * spvBitfieldSExtract(_9600, 16u, 8u))) + (spvBitfieldSExtract(2155905152u, 24u, 8u) * spvBitfieldSExtract(_9600, 24u, 8u))))) + _46_m0[0u].w))), int(0u)))), int(127u)));
            uint _9996 = uint(min(int(uint(max(int(uint(int((_42_m0[1u].x * float(int((((_9400 + (spvBitfieldSExtract(2155905152u, 0u, 8u) * spvBitfieldSExtract(_9670, 0u, 8u))) + (spvBitfieldSExtract(2155905152u, 8u, 8u) * spvBitfieldSExtract(_9670, 8u, 8u))) + (spvBitfieldSExtract(2155905152u, 16u, 8u) * spvBitfieldSExtract(_9670, 16u, 8u))) + (spvBitfieldSExtract(2155905152u, 24u, 8u) * spvBitfieldSExtract(_9670, 24u, 8u))))) + _46_m0[1u].x))), int(0u)))), int(127u)));
            uint _9997 = uint(min(int(uint(max(int(uint(int((_42_m0[1u].y * float(int((((_9416 + (spvBitfieldSExtract(2155905152u, 0u, 8u) * spvBitfieldSExtract(_9671, 0u, 8u))) + (spvBitfieldSExtract(2155905152u, 8u, 8u) * spvBitfieldSExtract(_9671, 8u, 8u))) + (spvBitfieldSExtract(2155905152u, 16u, 8u) * spvBitfieldSExtract(_9671, 16u, 8u))) + (spvBitfieldSExtract(2155905152u, 24u, 8u) * spvBitfieldSExtract(_9671, 24u, 8u))))) + _46_m0[1u].y))), int(0u)))), int(127u)));
            uint _9998 = uint(min(int(uint(max(int(uint(int((_42_m0[1u].z * float(int((((_9432 + (spvBitfieldSExtract(2155905152u, 0u, 8u) * spvBitfieldSExtract(_9672, 0u, 8u))) + (spvBitfieldSExtract(2155905152u, 8u, 8u) * spvBitfieldSExtract(_9672, 8u, 8u))) + (spvBitfieldSExtract(2155905152u, 16u, 8u) * spvBitfieldSExtract(_9672, 16u, 8u))) + (spvBitfieldSExtract(2155905152u, 24u, 8u) * spvBitfieldSExtract(_9672, 24u, 8u))))) + _46_m0[1u].z))), int(0u)))), int(127u)));
            uint _9999 = uint(min(int(uint(max(int(uint(int((_42_m0[1u].w * float(int((((_9448 + (spvBitfieldSExtract(2155905152u, 0u, 8u) * spvBitfieldSExtract(_9673, 0u, 8u))) + (spvBitfieldSExtract(2155905152u, 8u, 8u) * spvBitfieldSExtract(_9673, 8u, 8u))) + (spvBitfieldSExtract(2155905152u, 16u, 8u) * spvBitfieldSExtract(_9673, 16u, 8u))) + (spvBitfieldSExtract(2155905152u, 24u, 8u) * spvBitfieldSExtract(_9673, 24u, 8u))))) + _46_m0[1u].w))), int(0u)))), int(127u)));
            uint _10042 = uint(min(int(uint(max(int(uint(int((_42_m0[2u].x * float(int((((_9472 + (spvBitfieldSExtract(2155905152u, 0u, 8u) * spvBitfieldSExtract(_9742, 0u, 8u))) + (spvBitfieldSExtract(2155905152u, 8u, 8u) * spvBitfieldSExtract(_9742, 8u, 8u))) + (spvBitfieldSExtract(2155905152u, 16u, 8u) * spvBitfieldSExtract(_9742, 16u, 8u))) + (spvBitfieldSExtract(2155905152u, 24u, 8u) * spvBitfieldSExtract(_9742, 24u, 8u))))) + _46_m0[2u].x))), int(0u)))), int(127u)));
            uint _10043 = uint(min(int(uint(max(int(uint(int((_42_m0[2u].y * float(int((((_9488 + (spvBitfieldSExtract(2155905152u, 0u, 8u) * spvBitfieldSExtract(_9743, 0u, 8u))) + (spvBitfieldSExtract(2155905152u, 8u, 8u) * spvBitfieldSExtract(_9743, 8u, 8u))) + (spvBitfieldSExtract(2155905152u, 16u, 8u) * spvBitfieldSExtract(_9743, 16u, 8u))) + (spvBitfieldSExtract(2155905152u, 24u, 8u) * spvBitfieldSExtract(_9743, 24u, 8u))))) + _46_m0[2u].y))), int(0u)))), int(127u)));
            uint _10044 = uint(min(int(uint(max(int(uint(int((_42_m0[2u].z * float(int((((_9504 + (spvBitfieldSExtract(2155905152u, 0u, 8u) * spvBitfieldSExtract(_9744, 0u, 8u))) + (spvBitfieldSExtract(2155905152u, 8u, 8u) * spvBitfieldSExtract(_9744, 8u, 8u))) + (spvBitfieldSExtract(2155905152u, 16u, 8u) * spvBitfieldSExtract(_9744, 16u, 8u))) + (spvBitfieldSExtract(2155905152u, 24u, 8u) * spvBitfieldSExtract(_9744, 24u, 8u))))) + _46_m0[2u].z))), int(0u)))), int(127u)));
            uint _10045 = uint(min(int(uint(max(int(uint(int((_42_m0[2u].w * float(int((((_9520 + (spvBitfieldSExtract(2155905152u, 0u, 8u) * spvBitfieldSExtract(_9745, 0u, 8u))) + (spvBitfieldSExtract(2155905152u, 8u, 8u) * spvBitfieldSExtract(_9745, 8u, 8u))) + (spvBitfieldSExtract(2155905152u, 16u, 8u) * spvBitfieldSExtract(_9745, 16u, 8u))) + (spvBitfieldSExtract(2155905152u, 24u, 8u) * spvBitfieldSExtract(_9745, 24u, 8u))))) + _46_m0[2u].w))), int(0u)))), int(127u)));
            uint _10088 = uint(min(int(uint(max(int(uint(int((_42_m0[3u].x * float(int((((_9544 + (spvBitfieldSExtract(2155905152u, 0u, 8u) * spvBitfieldSExtract(_9814, 0u, 8u))) + (spvBitfieldSExtract(2155905152u, 8u, 8u) * spvBitfieldSExtract(_9814, 8u, 8u))) + (spvBitfieldSExtract(2155905152u, 16u, 8u) * spvBitfieldSExtract(_9814, 16u, 8u))) + (spvBitfieldSExtract(2155905152u, 24u, 8u) * spvBitfieldSExtract(_9814, 24u, 8u))))) + _46_m0[3u].x))), int(0u)))), int(127u)));
            uint _10089 = uint(min(int(uint(max(int(uint(int((_42_m0[3u].y * float(int((((_9560 + (spvBitfieldSExtract(2155905152u, 0u, 8u) * spvBitfieldSExtract(_9815, 0u, 8u))) + (spvBitfieldSExtract(2155905152u, 8u, 8u) * spvBitfieldSExtract(_9815, 8u, 8u))) + (spvBitfieldSExtract(2155905152u, 16u, 8u) * spvBitfieldSExtract(_9815, 16u, 8u))) + (spvBitfieldSExtract(2155905152u, 24u, 8u) * spvBitfieldSExtract(_9815, 24u, 8u))))) + _46_m0[3u].y))), int(0u)))), int(127u)));
            uint _10090 = uint(min(int(uint(max(int(uint(int((_42_m0[3u].z * float(int((((_9576 + (spvBitfieldSExtract(2155905152u, 0u, 8u) * spvBitfieldSExtract(_9816, 0u, 8u))) + (spvBitfieldSExtract(2155905152u, 8u, 8u) * spvBitfieldSExtract(_9816, 8u, 8u))) + (spvBitfieldSExtract(2155905152u, 16u, 8u) * spvBitfieldSExtract(_9816, 16u, 8u))) + (spvBitfieldSExtract(2155905152u, 24u, 8u) * spvBitfieldSExtract(_9816, 24u, 8u))))) + _46_m0[3u].z))), int(0u)))), int(127u)));
            uint _10091 = uint(min(int(uint(max(int(uint(int((_42_m0[3u].w * float(int((((_9592 + (spvBitfieldSExtract(2155905152u, 0u, 8u) * spvBitfieldSExtract(_9817, 0u, 8u))) + (spvBitfieldSExtract(2155905152u, 8u, 8u) * spvBitfieldSExtract(_9817, 8u, 8u))) + (spvBitfieldSExtract(2155905152u, 16u, 8u) * spvBitfieldSExtract(_9817, 16u, 8u))) + (spvBitfieldSExtract(2155905152u, 24u, 8u) * spvBitfieldSExtract(_9817, 24u, 8u))))) + _46_m0[3u].w))), int(0u)))), int(127u)));
            _20[uint3(gl_GlobalInvocationID.x, gl_GlobalInvocationID.y, 0u)] = uint4((((((_9950 >> 31u) << 7u) | (_9950 & 127u)) | ((((_9951 >> 31u) << 7u) | (_9951 & 127u)) << 8u)) | ((((_9952 >> 31u) << 7u) | (_9952 & 127u)) << 16u)) | ((((_9953 >> 31u) << 7u) | (_9953 & 127u)) << 24u), (((((_9996 >> 31u) << 7u) | (_9996 & 127u)) | ((((_9997 >> 31u) << 7u) | (_9997 & 127u)) << 8u)) | ((((_9998 >> 31u) << 7u) | (_9998 & 127u)) << 16u)) | ((((_9999 >> 31u) << 7u) | (_9999 & 127u)) << 24u), (((((_10042 >> 31u) << 7u) | (_10042 & 127u)) | ((((_10043 >> 31u) << 7u) | (_10043 & 127u)) << 8u)) | ((((_10044 >> 31u) << 7u) | (_10044 & 127u)) << 16u)) | ((((_10045 >> 31u) << 7u) | (_10045 & 127u)) << 24u), (((((_10088 >> 31u) << 7u) | (_10088 & 127u)) | ((((_10089 >> 31u) << 7u) | (_10089 & 127u)) << 8u)) | ((((_10090 >> 31u) << 7u) | (_10090 & 127u)) << 16u)) | ((((_10091 >> 31u) << 7u) | (_10091 & 127u)) << 24u));
        }
    }
}

[numthreads(8, 16, 1)]
void main(SPIRV_Cross_Input stage_input)
{
    gl_WorkGroupID = stage_input.gl_WorkGroupID;
    gl_LocalInvocationID = stage_input.gl_LocalInvocationID;
    gl_GlobalInvocationID = stage_input.gl_GlobalInvocationID;
    comp_main();
}
