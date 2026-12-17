#version 460
#extension GL_EXT_samplerless_texture_functions : require
#extension GL_EXT_spirv_intrinsics : require
layout(local_size_x = 8, local_size_y = 16, local_size_z = 1) in;

float _5783;

layout(set = 0, binding = 6, std140) uniform _30_32
{
    vec4 _m0[13];
} _32;

layout(set = 0, binding = 2, std140) uniform _35_37
{
    vec4 _m0[80];
} _37;

layout(set = 0, binding = 3, std140) uniform _40_42
{
    vec4 _m0[4];
} _42;

layout(set = 0, binding = 4, std140) uniform _44_46
{
    vec4 _m0[4];
} _46;

layout(set = 0, binding = 0) uniform usamplerBuffer _8;
layout(set = 0, binding = 8) uniform usamplerBuffer _9;
layout(set = 0, binding = 2) uniform texture2D _13;
layout(set = 0, binding = 3) uniform texture2D _14;
layout(set = 0, binding = 4) uniform texture2D _15;
layout(set = 0, binding = 5) uniform texture2D _16;
layout(set = 0, binding = 6) uniform texture2D _17;
layout(set = 0, binding = 0) uniform writeonly uimage2DArray _20;
layout(set = 0, binding = 1) uniform writeonly image2D _23;
layout(set = 0, binding = 2) uniform writeonly image2D _24;
layout(set = 0, binding = 3) uniform writeonly image2D _25;
layout(set = 0, binding = 4) uniform writeonly image2D _26;
layout(set = 0, binding = 0) uniform sampler _49;

spirv_instruction(set = "GLSL.std.450", id = 79) float spvNMin(float, float);
spirv_instruction(set = "GLSL.std.450", id = 79) vec2 spvNMin(vec2, vec2);
spirv_instruction(set = "GLSL.std.450", id = 79) vec3 spvNMin(vec3, vec3);
spirv_instruction(set = "GLSL.std.450", id = 79) vec4 spvNMin(vec4, vec4);
spirv_instruction(set = "GLSL.std.450", id = 80) float spvNMax(float, float);
spirv_instruction(set = "GLSL.std.450", id = 80) vec2 spvNMax(vec2, vec2);
spirv_instruction(set = "GLSL.std.450", id = 80) vec3 spvNMax(vec3, vec3);
spirv_instruction(set = "GLSL.std.450", id = 80) vec4 spvNMax(vec4, vec4);
spirv_instruction(set = "GLSL.std.450", id = 81) float spvNClamp(float, float, float);
spirv_instruction(set = "GLSL.std.450", id = 81) vec2 spvNClamp(vec2, vec2, vec2);
spirv_instruction(set = "GLSL.std.450", id = 81) vec3 spvNClamp(vec3, vec3, vec3);
spirv_instruction(set = "GLSL.std.450", id = 81) vec4 spvNClamp(vec4, vec4, vec4);

spirv_instruction (extensions = ["SPV_KHR_integer_dot_product"], capabilities = [6019, 6018], id = 4450)
uint spvSDot_uint_uint_uint(uint arg0, uint arg1, spirv_literal uint packedFormat);

uint ByteAddressMask(uint index, uint stride)
{
    return index & (4294967295u / stride);
}

void main()
{
    uvec4 _88 = floatBitsToUint(_32._m0[7u]);
    uint _92 = _88.z;
    uint _97 = _88.w;
    if (((gl_GlobalInvocationID.x >= _88.x) && (gl_GlobalInvocationID.x < _92)) || ((gl_GlobalInvocationID.y >= _88.y) && (gl_GlobalInvocationID.y < _97)))
    {
        imageStore(_20, ivec3(uvec3(gl_GlobalInvocationID.x, gl_GlobalInvocationID.y, 0u)), uvec4(0u));
    }
    else
    {
        if (!((gl_GlobalInvocationID.x >= _92) || (gl_GlobalInvocationID.y >= _97)))
        {
            uint _109 = (gl_LocalInvocationID.x + (gl_WorkGroupID.x << 3u)) << 1u;
            uint _110 = (gl_LocalInvocationID.y + (gl_WorkGroupID.y << 4u)) << 1u;
            float _111 = float(_109);
            float _112 = float(_110);
            uvec4 _116 = floatBitsToUint(_32._m0[9u]);
            uint _119 = _116.x + 4294967295u;
            uint _121 = _116.y + 4294967295u;
            float _130 = float(_119) / float(_116.z + 4294967295u);
            float _131 = float(_121) / float(_116.w + 4294967295u);
            float _132 = _130 * _111;
            float _133 = _131 * _112;
            float _135 = fract(_132);
            float _136 = fract(_133);
            uint _139 = uint(int(floor(_132)));
            uint _140 = uint(int(floor(_133)));
            uint _143 = min(max(_139, 0u), _119);
            uvec4 _148 = floatBitsToUint(_32._m0[11u]);
            uint _149 = _148.z;
            uint _150 = _149 * min(max(_140, 0u), _121);
            uint _151 = _150 + _143;
            uint _162 = ByteAddressMask(_151 * 2u, 4u);
            uvec2 _169 = uvec2(texelFetch(_8, int(_162)).x, texelFetch(_8, int(_162 + 1u)).x);
            uint _170 = _169.x;
            uint _171 = _169.y;
            float _184 = 1.0 - _135;
            float _186 = 1.0 - _136;
            float _187 = _186 * _184;
            uint _194 = min(max((_139 + 1u), 0u), _119);
            uint _195 = _150 + _194;
            uint _198 = ByteAddressMask(_195 * 2u, 4u);
            uvec2 _204 = uvec2(texelFetch(_8, int(_198)).x, texelFetch(_8, int(_198 + 1u)).x);
            uint _205 = _204.x;
            uint _206 = _204.y;
            float _217 = _186 * _135;
            uint _229 = _149 * min(max((_140 + 1u), 0u), _121);
            uint _230 = _229 + _143;
            uint _233 = ByteAddressMask(_230 * 2u, 4u);
            uvec2 _239 = uvec2(texelFetch(_8, int(_233)).x, texelFetch(_8, int(_233 + 1u)).x);
            uint _240 = _239.x;
            uint _241 = _239.y;
            float _252 = _184 * _136;
            uint _261 = _229 + _194;
            uint _264 = ByteAddressMask(_261 * 2u, 4u);
            uvec2 _270 = uvec2(texelFetch(_8, int(_264)).x, texelFetch(_8, int(_264 + 1u)).x);
            uint _271 = _270.x;
            uint _272 = _270.y;
            float _283 = _136 * _135;
            float _299 = _111 + 0.5;
            float _301 = _112 + 0.5;
            uvec4 _306 = floatBitsToUint(_32._m0[0u]);
            uint _307 = _306.x;
            uint _308 = _306.y;
            float _309 = float(_307);
            float _310 = float(_308);
            uvec4 _317 = floatBitsToUint(_32._m0[1u]);
            uint _318 = _317.x;
            uint _319 = _317.y;
            float _320 = float(_318);
            float _321 = float(_319);
            uint _326 = _306.z + _307;
            uint _327 = _306.w + _308;
            float _330 = float(_326) + (-0.50010001659393310546875);
            float _332 = float(_327) + (-0.50010001659393310546875);
            float _333 = _309 + 0.50010001659393310546875;
            float _335 = _310 + 0.50010001659393310546875;
            uint _349 = _317.z + _318;
            uint _350 = _317.w + _319;
            float _353 = float(_349) + (-0.50010001659393310546875);
            float _354 = float(_350) + (-0.50010001659393310546875);
            float _355 = _320 + 0.50010001659393310546875;
            float _356 = _321 + 0.50010001659393310546875;
            uvec4 _372 = floatBitsToUint(_32._m0[3u]);
            uint _373 = _372.x;
            uint _374 = _372.y;
            float _375 = float(_373);
            float _376 = float(_374);
            uvec4 _384 = floatBitsToUint(_32._m0[8u]);
            uint _385 = _384.z;
            uint _386 = _384.w;
            uint _397 = uint(int(floor(((_32._m0[2u].z * _299) * _375) + _32._m0[5u].z) + 0.5));
            uint _398 = uint(int(floor(((_32._m0[2u].w * _301) * _376) + _32._m0[5u].w) + 0.5));
            uint _399 = _397 + _385;
            uint _400 = _398 + _386;
            uint _405 = (_385 + 4294967295u) + _373;
            uint _407 = (_386 + 4294967295u) + _374;
            uint _412 = uint(min(int(uint(max(int(_399 + 4294967295u), int(_385)))), int(_405)));
            uint _413 = uint(min(int(uint(max(int(_400 + 4294967295u), int(_386)))), int(_407)));
            uint _419 = uint(min(int(uint(max(int(_399 + 1u), int(_385)))), int(_405)));
            uint _425 = uint(min(int(uint(max(int(_400 + 1u), int(_386)))), int(_407)));
            uvec4 _436 = floatBitsToUint(_32._m0[4u]);
            uint _437 = _436.x;
            uint _438 = _436.y;
            uint _439 = _437 + 4294967295u;
            uint _440 = _438 + 4294967295u;
            uint _443 = uint(min(int(uint(max(int(_397), int(0u)))), int(_439)));
            uint _445 = _437 * uint(min(int(uint(max(int(_398), int(0u)))), int(_440)));
            uint _446 = _445 + _443;
            uvec4 _449 = texelFetch(_9, int(ByteAddressMask(_446, 4u)));
            uint _450 = _449.x;
            float _459;
            if (_450 == 0u)
            {
                _459 = (-1000.0) - texelFetch(_16, ivec2(uvec2(_399, _400)), int(0u)).x;
            }
            else
            {
                _459 = 1.0 - (float((_450 >> 16u) & 32767u) * 3.0518509447574615478515625e-05);
            }
            uint _465 = uint(min(int(uint(max(int(_397 + 4294967295u), int(0u)))), int(_439)));
            uint _467 = _437 * uint(min(int(uint(max(int(_398 + 4294967295u), int(0u)))), int(_440)));
            uint _468 = _467 + _465;
            uvec4 _471 = texelFetch(_9, int(ByteAddressMask(_468, 4u)));
            uint _472 = _471.x;
            float _479;
            if (_472 == 0u)
            {
                _479 = (-1000.0) - texelFetch(_16, ivec2(uvec2(_412, _413)), int(0u)).x;
            }
            else
            {
                _479 = 1.0 - (float((_472 >> 16u) & 32767u) * 3.0518509447574615478515625e-05);
            }
            uint _483 = uint(min(int(uint(max(int(_397 + 1u), int(0u)))), int(_439)));
            uint _484 = _467 + _483;
            uvec4 _487 = texelFetch(_9, int(ByteAddressMask(_484, 4u)));
            uint _488 = _487.x;
            float _495;
            if (_488 == 0u)
            {
                _495 = (-1000.0) - texelFetch(_16, ivec2(uvec2(_419, _413)), int(0u)).x;
            }
            else
            {
                _495 = 1.0 - (float((_488 >> 16u) & 32767u) * 3.0518509447574615478515625e-05);
            }
            uint _500 = _437 * uint(min(int(uint(max(int(_398 + 1u), int(0u)))), int(_440)));
            uint _501 = _500 + _465;
            uvec4 _504 = texelFetch(_9, int(ByteAddressMask(_501, 4u)));
            uint _505 = _504.x;
            float _512;
            if (_505 == 0u)
            {
                _512 = (-1000.0) - texelFetch(_16, ivec2(uvec2(_412, _425)), int(0u)).x;
            }
            else
            {
                _512 = 1.0 - (float((_505 >> 16u) & 32767u) * 3.0518509447574615478515625e-05);
            }
            uint _514 = _500 + _483;
            uvec4 _517 = texelFetch(_9, int(ByteAddressMask(_514, 4u)));
            uint _518 = _517.x;
            float _525;
            if (_518 == 0u)
            {
                _525 = (-1000.0) - texelFetch(_16, ivec2(uvec2(_419, _425)), int(0u)).x;
            }
            else
            {
                _525 = 1.0 - (float((_518 >> 16u) & 32767u) * 3.0518509447574615478515625e-05);
            }
            uint _532 = _373 + 4294967295u;
            uint _533 = _374 + 4294967295u;
            float _538 = spvNMax((-0.0) - _479, (-0.0) - _495);
            float _539 = spvNMax((-0.0) - _512, (-0.0) - _525);
            bool _540 = _538 > _539;
            bool _544 = spvNMax(_538, _539) > ((-0.0) - _459);
            uint _551 = uint(min(int(uint(max(int((_544 ? (_540 ? ((_479 < _495) ? 4294967295u : 1u) : ((_512 < _525) ? 4294967295u : 1u)) : 0u) + _397), int(0u)))), int(_532)));
            uint _552 = uint(min(int(uint(max(int((_544 ? (_540 ? 4294967295u : 1u) : 0u) + _398), int(0u)))), int(_533)));
            uint _554 = (_437 * _552) + _551;
            uvec4 _557 = texelFetch(_9, int(ByteAddressMask(_554, 4u)));
            uint _558 = _557.x;
            bool _5774;
            float _5802;
            float _5804;
            float _5806;
            if (_558 == 0u)
            {
                _5802 = _5783;
                _5804 = _5783;
                _5806 = _5783;
                _5774 = true;
            }
            else
            {
                uint _561 = _554 + (_438 * _437);
                uvec4 _564 = texelFetch(_9, int(ByteAddressMask(_561, 4u)));
                uint _565 = _564.x;
                vec2 _566 = unpackHalf2x16(_558);
                float _567 = _566.x;
                float _571;
                if (_565 == 0u)
                {
                    _571 = 0.0;
                }
                else
                {
                    _571 = unpackHalf2x16(_565).x;
                }
                float _597 = spvNClamp(((spvNMax(abs(((_299 * 2.0) * _32._m0[2u].z) + (-1.0)), abs(((_301 * 2.0) * _32._m0[2u].w) + (-1.0))) + (-0.800000011920928955078125)) * 5.000000476837158203125) + 0.25, 0.0, 1.0) * 0.099000036716461181640625;
                float _5801;
                float _5803;
                float _5805;
                bool _5807;
                if (!((1.0 - spvNClamp((((-0.89999997615814208984375) - _597) + spvNMax(abs(((_32._m0[2u].z * 2.0) * (_299 - (_32._m0[6u].z * _567))) + (-1.0)), abs(((_32._m0[2u].w * 2.0) * (_301 - (_32._m0[6u].w * _571))) + (-1.0)))) / (0.10000002384185791015625 - _597), 0.0, 1.0)) >= texelFetch(_17, ivec2(uvec2(_109 & 30u, _110 & 30u)), int(0u)).x))
                {
                    _5801 = _5783;
                    _5803 = _5783;
                    _5805 = _5783;
                    _5807 = true;
                }
                else
                {
                    _5801 = _567;
                    _5803 = _571;
                    _5805 = 1.0;
                    _5807 = false;
                }
                _5802 = _5801;
                _5804 = _5803;
                _5806 = _5805;
                _5774 = _5807;
            }
            float _646;
            float _647;
            float _648;
            if (_5774)
            {
                uint _626 = _384.x;
                uint _627 = _384.y;
                vec4 _638 = texelFetch(_15, ivec2(uvec2(min(max((_626 + _551), _626), ((_626 + 4294967295u) + _373)), min(max((_627 + _552), _627), ((_627 + 4294967295u) + _374)))), int(0u));
                _646 = _32._m0[5u].x * _638.x;
                _647 = _32._m0[5u].y * _638.y;
                _648 = 0.0;
            }
            else
            {
                _646 = _5802;
                _647 = _5804;
                _648 = _5806;
            }
            float _654 = _32._m0[12u].z / (1.0 - _32._m0[12u].z);
            uvec4 _657 = floatBitsToUint(_32._m0[2u]);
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
                _696 = 0.0;
                _697 = 0.0;
                _698 = 0.0;
            }
            else
            {
                float _675 = float(int(_307));
                float _676 = float(int(_308));
                vec4 _691 = textureLod(sampler2D(_13, _49), vec2(spvNMin(spvNMax((_299 + _675) + ((_654 * _646) * _32._m0[6u].z), _675 + 0.50010001659393310546875), float(int(_326)) + (-0.50010001659393310546875)) * _32._m0[10u].z, spvNMin(spvNMax((_301 + _676) + ((_654 * _647) * _32._m0[6u].w), _676 + 0.50010001659393310546875), float(int(_327)) + (-0.50010001659393310546875)) * _32._m0[10u].w), 0.0);
                _696 = _691.x;
                _697 = _691.y;
                _698 = _691.z;
            }
            uint _699 = _307 + _109;
            uint _700 = _308 + _110;
            vec4 _701 = texelFetch(_13, ivec2(uvec2(_699, _700)), int(0u));
            float _703 = _701.x;
            float _704 = _701.y;
            float _705 = _701.z;
            vec4 _707 = textureLod(sampler2D(_13, _49), vec2(_32._m0[10u].z * spvNMin(spvNMax(((_32._m0[11u].w * ((((unpackHalf2x16(_205).x * _217) + (unpackHalf2x16(_170).x * _187)) + (unpackHalf2x16(_240).x * _252)) + (unpackHalf2x16(_271).x * _283))) + _299) + _309, _333), _330), _32._m0[10u].w * spvNMin(spvNMax(((_32._m0[11u].w * ((((unpackHalf2x16(_205 >> 16u).x * _217) + (unpackHalf2x16(_170 >> 16u).x * _187)) + (unpackHalf2x16(_240 >> 16u).x * _252)) + (unpackHalf2x16(_271 >> 16u).x * _283))) + _301) + _310, _335), _332)), 0.0);
            float _712 = spvNClamp(_707.x, 0.0, 1.0);
            float _713 = spvNClamp(_707.y, 0.0, 1.0);
            float _714 = spvNClamp(_707.z, 0.0, 1.0);
            float _745;
            float _746;
            float _747;
            if (_662)
            {
                _745 = 0.0;
                _746 = 0.0;
                _747 = 0.0;
            }
            else
            {
                float _725 = float(int(_318));
                float _726 = float(int(_319));
                vec4 _740 = textureLod(sampler2D(_14, _49), vec2(spvNMin(spvNMax((_299 + _725) - (_32._m0[6u].z * _646), _725 + 0.50010001659393310546875), float(int(_349)) + (-0.50010001659393310546875)) * _32._m0[11u].x, spvNMin(spvNMax((_301 + _726) - (_32._m0[6u].w * _647), _726 + 0.50010001659393310546875), float(int(_350)) + (-0.50010001659393310546875)) * _32._m0[11u].y), 0.0);
                _745 = _740.x;
                _746 = _740.y;
                _747 = _740.z;
            }
            uint _748 = _318 + _109;
            uint _749 = _319 + _110;
            vec4 _750 = texelFetch(_14, ivec2(uvec2(_748, _749)), int(0u));
            float _752 = _750.x;
            float _753 = _750.y;
            float _754 = _750.z;
            vec4 _756 = textureLod(sampler2D(_14, _49), vec2(_32._m0[11u].x * spvNMin(spvNMax(((_32._m0[11u].w * ((((unpackHalf2x16(_206).x * _217) + (unpackHalf2x16(_171).x * _187)) + (unpackHalf2x16(_241).x * _252)) + (unpackHalf2x16(_272).x * _283))) + _299) + _320, _355), _353), _32._m0[11u].y * spvNMin(spvNMax(((_32._m0[11u].w * ((((unpackHalf2x16(_206 >> 16u).x * _217) + (unpackHalf2x16(_171 >> 16u).x * _187)) + (unpackHalf2x16(_241 >> 16u).x * _252)) + (unpackHalf2x16(_272 >> 16u).x * _283))) + _301) + _321, _356), _354)), 0.0);
            float _761 = spvNClamp(_756.x, 0.0, 1.0);
            float _762 = spvNClamp(_756.y, 0.0, 1.0);
            float _763 = spvNClamp(_756.z, 0.0, 1.0);
            uint _764 = _109 | 1u;
            float _765 = float(_764);
            float _766 = _130 * _765;
            float _767 = fract(_766);
            uint _769 = uint(int(floor(_766)));
            uint _771 = min(max(_769, 0u), _119);
            uint _772 = _150 + _771;
            uint _775 = ByteAddressMask(_772 * 2u, 4u);
            uvec2 _781 = uvec2(texelFetch(_8, int(_775)).x, texelFetch(_8, int(_775 + 1u)).x);
            uint _782 = _781.x;
            uint _783 = _781.y;
            float _794 = 1.0 - _767;
            float _795 = _186 * _794;
            uint _802 = min(max((_769 + 1u), 0u), _119);
            uint _803 = _150 + _802;
            uint _806 = ByteAddressMask(_803 * 2u, 4u);
            uvec2 _812 = uvec2(texelFetch(_8, int(_806)).x, texelFetch(_8, int(_806 + 1u)).x);
            uint _813 = _812.x;
            uint _814 = _812.y;
            float _825 = _186 * _767;
            uint _834 = _229 + _771;
            uint _837 = ByteAddressMask(_834 * 2u, 4u);
            uvec2 _843 = uvec2(texelFetch(_8, int(_837)).x, texelFetch(_8, int(_837 + 1u)).x);
            uint _844 = _843.x;
            uint _845 = _843.y;
            float _856 = _794 * _136;
            uint _865 = _229 + _802;
            uint _868 = ByteAddressMask(_865 * 2u, 4u);
            uvec2 _874 = uvec2(texelFetch(_8, int(_868)).x, texelFetch(_8, int(_868 + 1u)).x);
            uint _875 = _874.x;
            uint _876 = _874.y;
            float _887 = _136 * _767;
            float _900 = _765 + 0.5;
            uint _926 = uint(int(floor(((_32._m0[2u].z * _900) * _375) + _32._m0[5u].z) + 0.5));
            uint _927 = _926 + _385;
            uint _933 = uint(min(int(uint(max(int(_927 + 4294967295u), int(_385)))), int(_405)));
            uint _939 = uint(min(int(uint(max(int(_927 + 1u), int(_385)))), int(_405)));
            uint _951 = uint(min(int(uint(max(int(_926), int(0u)))), int(_439)));
            uint _952 = _445 + _951;
            uvec4 _955 = texelFetch(_9, int(ByteAddressMask(_952, 4u)));
            uint _956 = _955.x;
            float _963;
            if (_956 == 0u)
            {
                _963 = (-1000.0) - texelFetch(_16, ivec2(uvec2(_927, _400)), int(0u)).x;
            }
            else
            {
                _963 = 1.0 - (float((_956 >> 16u) & 32767u) * 3.0518509447574615478515625e-05);
            }
            uint _967 = uint(min(int(uint(max(int(_926 + 4294967295u), int(0u)))), int(_439)));
            uint _968 = _467 + _967;
            uvec4 _971 = texelFetch(_9, int(ByteAddressMask(_968, 4u)));
            uint _972 = _971.x;
            float _979;
            if (_972 == 0u)
            {
                _979 = (-1000.0) - texelFetch(_16, ivec2(uvec2(_933, _413)), int(0u)).x;
            }
            else
            {
                _979 = 1.0 - (float((_972 >> 16u) & 32767u) * 3.0518509447574615478515625e-05);
            }
            uint _983 = uint(min(int(uint(max(int(_926 + 1u), int(0u)))), int(_439)));
            uint _984 = _467 + _983;
            uvec4 _987 = texelFetch(_9, int(ByteAddressMask(_984, 4u)));
            uint _988 = _987.x;
            float _995;
            if (_988 == 0u)
            {
                _995 = (-1000.0) - texelFetch(_16, ivec2(uvec2(_939, _413)), int(0u)).x;
            }
            else
            {
                _995 = 1.0 - (float((_988 >> 16u) & 32767u) * 3.0518509447574615478515625e-05);
            }
            uint _997 = _500 + _967;
            uvec4 _1000 = texelFetch(_9, int(ByteAddressMask(_997, 4u)));
            uint _1001 = _1000.x;
            float _1008;
            if (_1001 == 0u)
            {
                _1008 = (-1000.0) - texelFetch(_16, ivec2(uvec2(_933, _425)), int(0u)).x;
            }
            else
            {
                _1008 = 1.0 - (float((_1001 >> 16u) & 32767u) * 3.0518509447574615478515625e-05);
            }
            uint _1010 = _500 + _983;
            uvec4 _1013 = texelFetch(_9, int(ByteAddressMask(_1010, 4u)));
            uint _1014 = _1013.x;
            float _1021;
            if (_1014 == 0u)
            {
                _1021 = (-1000.0) - texelFetch(_16, ivec2(uvec2(_939, _425)), int(0u)).x;
            }
            else
            {
                _1021 = 1.0 - (float((_1014 >> 16u) & 32767u) * 3.0518509447574615478515625e-05);
            }
            float _1031 = spvNMax((-0.0) - _979, (-0.0) - _995);
            float _1032 = spvNMax((-0.0) - _1008, (-0.0) - _1021);
            bool _1033 = _1031 > _1032;
            bool _1037 = spvNMax(_1031, _1032) > ((-0.0) - _963);
            uint _1044 = uint(min(int(uint(max(int((_1037 ? (_1033 ? ((_979 < _995) ? 4294967295u : 1u) : ((_1008 < _1021) ? 4294967295u : 1u)) : 0u) + _926), int(0u)))), int(_532)));
            uint _1045 = uint(min(int(uint(max(int((_1037 ? (_1033 ? 4294967295u : 1u) : 0u) + _398), int(0u)))), int(_533)));
            uint _1047 = (_437 * _1045) + _1044;
            uvec4 _1050 = texelFetch(_9, int(ByteAddressMask(_1047, 4u)));
            uint _1051 = _1050.x;
            bool _5777;
            float _5796;
            float _5798;
            float _5800;
            if (_1051 == 0u)
            {
                _5796 = _5783;
                _5798 = _5783;
                _5800 = _5783;
                _5777 = true;
            }
            else
            {
                uint _1054 = _1047 + (_438 * _437);
                uvec4 _1057 = texelFetch(_9, int(ByteAddressMask(_1054, 4u)));
                uint _1058 = _1057.x;
                vec2 _1059 = unpackHalf2x16(_1051);
                float _1060 = _1059.x;
                float _1064;
                if (_1058 == 0u)
                {
                    _1064 = 0.0;
                }
                else
                {
                    _1064 = unpackHalf2x16(_1058).x;
                }
                float _1084 = spvNClamp(((spvNMax(abs(((_900 * 2.0) * _32._m0[2u].z) + (-1.0)), abs(((_301 * 2.0) * _32._m0[2u].w) + (-1.0))) + (-0.800000011920928955078125)) * 5.000000476837158203125) + 0.25, 0.0, 1.0) * 0.099000036716461181640625;
                float _5795;
                float _5797;
                float _5799;
                bool _5808;
                if (!((1.0 - spvNClamp((((-0.89999997615814208984375) - _1084) + spvNMax(abs(((_32._m0[2u].z * 2.0) * (_900 - (_32._m0[6u].z * _1060))) + (-1.0)), abs(((_32._m0[2u].w * 2.0) * (_301 - (_32._m0[6u].w * _1064))) + (-1.0)))) / (0.10000002384185791015625 - _1084), 0.0, 1.0)) >= texelFetch(_17, ivec2(uvec2(_764 & 31u, _110 & 30u)), int(0u)).x))
                {
                    _5795 = _5783;
                    _5797 = _5783;
                    _5799 = _5783;
                    _5808 = true;
                }
                else
                {
                    _5795 = _1060;
                    _5797 = _1064;
                    _5799 = 1.0;
                    _5808 = false;
                }
                _5796 = _5795;
                _5798 = _5797;
                _5800 = _5799;
                _5777 = _5808;
            }
            float _1129;
            float _1130;
            float _1131;
            if (_5777)
            {
                uint _1109 = _384.x;
                uint _1110 = _384.y;
                vec4 _1121 = texelFetch(_15, ivec2(uvec2(min(max((_1109 + _1044), _1109), ((_1109 + 4294967295u) + _373)), min(max((_1110 + _1045), _1110), ((_1110 + 4294967295u) + _374)))), int(0u));
                _1129 = _32._m0[5u].x * _1121.x;
                _1130 = _32._m0[5u].y * _1121.y;
                _1131 = 0.0;
            }
            else
            {
                _1129 = _5796;
                _1130 = _5798;
                _1131 = _5800;
            }
            bool _1132 = _764 >= _658;
            bool _1133 = _1132 || _661;
            float _1166;
            float _1167;
            float _1168;
            if (_1133)
            {
                _1166 = 0.0;
                _1167 = 0.0;
                _1168 = 0.0;
            }
            else
            {
                float _1146 = float(int(_307));
                float _1147 = float(int(_308));
                vec4 _1161 = textureLod(sampler2D(_13, _49), vec2(spvNMin(spvNMax((_900 + _1146) + ((_654 * _1129) * _32._m0[6u].z), _1146 + 0.50010001659393310546875), float(int(_326)) + (-0.50010001659393310546875)) * _32._m0[10u].z, spvNMin(spvNMax((_301 + _1147) + ((_654 * _1130) * _32._m0[6u].w), _1147 + 0.50010001659393310546875), float(int(_327)) + (-0.50010001659393310546875)) * _32._m0[10u].w), 0.0);
                _1166 = _1161.x;
                _1167 = _1161.y;
                _1168 = _1161.z;
            }
            uint _1169 = _307 + _764;
            vec4 _1170 = texelFetch(_13, ivec2(uvec2(_1169, _700)), int(0u));
            float _1172 = _1170.x;
            float _1173 = _1170.y;
            float _1174 = _1170.z;
            vec4 _1176 = textureLod(sampler2D(_13, _49), vec2(_32._m0[10u].z * spvNMin(spvNMax(((_32._m0[11u].w * ((((unpackHalf2x16(_813).x * _825) + (unpackHalf2x16(_782).x * _795)) + (unpackHalf2x16(_844).x * _856)) + (unpackHalf2x16(_875).x * _887))) + _900) + _309, _333), _330), _32._m0[10u].w * spvNMin(spvNMax(((_32._m0[11u].w * ((((unpackHalf2x16(_813 >> 16u).x * _825) + (unpackHalf2x16(_782 >> 16u).x * _795)) + (unpackHalf2x16(_844 >> 16u).x * _856)) + (unpackHalf2x16(_875 >> 16u).x * _887))) + _301) + _310, _335), _332)), 0.0);
            float _1181 = spvNClamp(_1176.x, 0.0, 1.0);
            float _1182 = spvNClamp(_1176.y, 0.0, 1.0);
            float _1183 = spvNClamp(_1176.z, 0.0, 1.0);
            float _1214;
            float _1215;
            float _1216;
            if (_1133)
            {
                _1214 = 0.0;
                _1215 = 0.0;
                _1216 = 0.0;
            }
            else
            {
                float _1194 = float(int(_318));
                float _1195 = float(int(_319));
                vec4 _1209 = textureLod(sampler2D(_14, _49), vec2(spvNMin(spvNMax((_900 + _1194) - (_32._m0[6u].z * _1129), _1194 + 0.50010001659393310546875), float(int(_349)) + (-0.50010001659393310546875)) * _32._m0[11u].x, spvNMin(spvNMax((_301 + _1195) - (_32._m0[6u].w * _1130), _1195 + 0.50010001659393310546875), float(int(_350)) + (-0.50010001659393310546875)) * _32._m0[11u].y), 0.0);
                _1214 = _1209.x;
                _1215 = _1209.y;
                _1216 = _1209.z;
            }
            uint _1217 = _318 + _764;
            vec4 _1218 = texelFetch(_14, ivec2(uvec2(_1217, _749)), int(0u));
            float _1220 = _1218.x;
            float _1221 = _1218.y;
            float _1222 = _1218.z;
            vec4 _1224 = textureLod(sampler2D(_14, _49), vec2(_32._m0[11u].x * spvNMin(spvNMax(((_32._m0[11u].w * ((((unpackHalf2x16(_814).x * _825) + (unpackHalf2x16(_783).x * _795)) + (unpackHalf2x16(_845).x * _856)) + (unpackHalf2x16(_876).x * _887))) + _900) + _320, _355), _353), _32._m0[11u].y * spvNMin(spvNMax(((_32._m0[11u].w * ((((unpackHalf2x16(_814 >> 16u).x * _825) + (unpackHalf2x16(_783 >> 16u).x * _795)) + (unpackHalf2x16(_845 >> 16u).x * _856)) + (unpackHalf2x16(_876 >> 16u).x * _887))) + _301) + _321, _356), _354)), 0.0);
            float _1229 = spvNClamp(_1224.x, 0.0, 1.0);
            float _1230 = spvNClamp(_1224.y, 0.0, 1.0);
            float _1231 = spvNClamp(_1224.z, 0.0, 1.0);
            uint _1232 = _110 | 1u;
            float _1233 = float(_1232);
            float _1234 = _131 * _1233;
            float _1235 = fract(_1234);
            uint _1237 = uint(int(floor(_1234)));
            uint _1240 = _149 * min(max(_1237, 0u), _121);
            uint _1241 = _1240 + _143;
            uint _1244 = ByteAddressMask(_1241 * 2u, 4u);
            uvec2 _1250 = uvec2(texelFetch(_8, int(_1244)).x, texelFetch(_8, int(_1244 + 1u)).x);
            uint _1251 = _1250.x;
            uint _1252 = _1250.y;
            float _1263 = 1.0 - _1235;
            float _1264 = _1263 * _184;
            uint _1269 = _1240 + _194;
            uint _1272 = ByteAddressMask(_1269 * 2u, 4u);
            uvec2 _1278 = uvec2(texelFetch(_8, int(_1272)).x, texelFetch(_8, int(_1272 + 1u)).x);
            uint _1279 = _1278.x;
            uint _1280 = _1278.y;
            float _1291 = _1263 * _135;
            uint _1303 = _149 * min(max((_1237 + 1u), 0u), _121);
            uint _1304 = _1303 + _143;
            uint _1307 = ByteAddressMask(_1304 * 2u, 4u);
            uvec2 _1313 = uvec2(texelFetch(_8, int(_1307)).x, texelFetch(_8, int(_1307 + 1u)).x);
            uint _1314 = _1313.x;
            uint _1315 = _1313.y;
            float _1326 = _184 * _1235;
            uint _1335 = _1303 + _194;
            uint _1338 = ByteAddressMask(_1335 * 2u, 4u);
            uvec2 _1344 = uvec2(texelFetch(_8, int(_1338)).x, texelFetch(_8, int(_1338 + 1u)).x);
            uint _1345 = _1344.x;
            uint _1346 = _1344.y;
            float _1357 = _1235 * _135;
            float _1370 = _1233 + 0.5;
            uint _1396 = uint(int(floor(((_32._m0[2u].w * _1370) * _376) + _32._m0[5u].w) + 0.5));
            uint _1397 = _1396 + _386;
            uint _1403 = uint(min(int(uint(max(int(_1397 + 4294967295u), int(_386)))), int(_407)));
            uint _1412 = uint(min(int(uint(max(int(_1397 + 1u), int(_386)))), int(_407)));
            uint _1422 = _437 * uint(min(int(uint(max(int(_1396), int(0u)))), int(_440)));
            uint _1423 = _1422 + _443;
            uvec4 _1426 = texelFetch(_9, int(ByteAddressMask(_1423, 4u)));
            uint _1427 = _1426.x;
            float _1434;
            if (_1427 == 0u)
            {
                _1434 = (-1000.0) - texelFetch(_16, ivec2(uvec2(_399, _1397)), int(0u)).x;
            }
            else
            {
                _1434 = 1.0 - (float((_1427 >> 16u) & 32767u) * 3.0518509447574615478515625e-05);
            }
            uint _1439 = _437 * uint(min(int(uint(max(int(_1396 + 4294967295u), int(0u)))), int(_440)));
            uint _1440 = _1439 + _465;
            uvec4 _1443 = texelFetch(_9, int(ByteAddressMask(_1440, 4u)));
            uint _1444 = _1443.x;
            float _1451;
            if (_1444 == 0u)
            {
                _1451 = (-1000.0) - texelFetch(_16, ivec2(uvec2(_412, _1403)), int(0u)).x;
            }
            else
            {
                _1451 = 1.0 - (float((_1444 >> 16u) & 32767u) * 3.0518509447574615478515625e-05);
            }
            uint _1453 = _1439 + _483;
            uvec4 _1456 = texelFetch(_9, int(ByteAddressMask(_1453, 4u)));
            uint _1457 = _1456.x;
            float _1464;
            if (_1457 == 0u)
            {
                _1464 = (-1000.0) - texelFetch(_16, ivec2(uvec2(_419, _1403)), int(0u)).x;
            }
            else
            {
                _1464 = 1.0 - (float((_1457 >> 16u) & 32767u) * 3.0518509447574615478515625e-05);
            }
            uint _1469 = _437 * uint(min(int(uint(max(int(_1396 + 1u), int(0u)))), int(_440)));
            uint _1470 = _1469 + _465;
            uvec4 _1473 = texelFetch(_9, int(ByteAddressMask(_1470, 4u)));
            uint _1474 = _1473.x;
            float _1481;
            if (_1474 == 0u)
            {
                _1481 = (-1000.0) - texelFetch(_16, ivec2(uvec2(_412, _1412)), int(0u)).x;
            }
            else
            {
                _1481 = 1.0 - (float((_1474 >> 16u) & 32767u) * 3.0518509447574615478515625e-05);
            }
            uint _1483 = _1469 + _483;
            uvec4 _1486 = texelFetch(_9, int(ByteAddressMask(_1483, 4u)));
            uint _1487 = _1486.x;
            float _1494;
            if (_1487 == 0u)
            {
                _1494 = (-1000.0) - texelFetch(_16, ivec2(uvec2(_419, _1412)), int(0u)).x;
            }
            else
            {
                _1494 = 1.0 - (float((_1487 >> 16u) & 32767u) * 3.0518509447574615478515625e-05);
            }
            float _1504 = spvNMax((-0.0) - _1451, (-0.0) - _1464);
            float _1505 = spvNMax((-0.0) - _1481, (-0.0) - _1494);
            bool _1506 = _1504 > _1505;
            bool _1510 = spvNMax(_1504, _1505) > ((-0.0) - _1434);
            uint _1517 = uint(min(int(uint(max(int((_1510 ? (_1506 ? ((_1451 < _1464) ? 4294967295u : 1u) : ((_1481 < _1494) ? 4294967295u : 1u)) : 0u) + _397), int(0u)))), int(_532)));
            uint _1518 = uint(min(int(uint(max(int((_1510 ? (_1506 ? 4294967295u : 1u) : 0u) + _1396), int(0u)))), int(_533)));
            uint _1520 = (_437 * _1518) + _1517;
            uvec4 _1523 = texelFetch(_9, int(ByteAddressMask(_1520, 4u)));
            uint _1524 = _1523.x;
            bool _5779;
            float _5790;
            float _5792;
            float _5794;
            if (_1524 == 0u)
            {
                _5790 = _5783;
                _5792 = _5783;
                _5794 = _5783;
                _5779 = true;
            }
            else
            {
                uint _1527 = _1520 + (_438 * _437);
                uvec4 _1530 = texelFetch(_9, int(ByteAddressMask(_1527, 4u)));
                uint _1531 = _1530.x;
                vec2 _1532 = unpackHalf2x16(_1524);
                float _1533 = _1532.x;
                float _1537;
                if (_1531 == 0u)
                {
                    _1537 = 0.0;
                }
                else
                {
                    _1537 = unpackHalf2x16(_1531).x;
                }
                float _1556 = spvNClamp(((spvNMax(abs(((_299 * 2.0) * _32._m0[2u].z) + (-1.0)), abs(((_1370 * 2.0) * _32._m0[2u].w) + (-1.0))) + (-0.800000011920928955078125)) * 5.000000476837158203125) + 0.25, 0.0, 1.0) * 0.099000036716461181640625;
                float _5789;
                float _5791;
                float _5793;
                bool _5809;
                if (!((1.0 - spvNClamp((((-0.89999997615814208984375) - _1556) + spvNMax(abs(((_32._m0[2u].z * 2.0) * (_299 - (_32._m0[6u].z * _1533))) + (-1.0)), abs(((_32._m0[2u].w * 2.0) * (_1370 - (_32._m0[6u].w * _1537))) + (-1.0)))) / (0.10000002384185791015625 - _1556), 0.0, 1.0)) >= texelFetch(_17, ivec2(uvec2(_109 & 30u, _1232 & 31u)), int(0u)).x))
                {
                    _5789 = _5783;
                    _5791 = _5783;
                    _5793 = _5783;
                    _5809 = true;
                }
                else
                {
                    _5789 = _1533;
                    _5791 = _1537;
                    _5793 = 1.0;
                    _5809 = false;
                }
                _5790 = _5789;
                _5792 = _5791;
                _5794 = _5793;
                _5779 = _5809;
            }
            float _1601;
            float _1602;
            float _1603;
            if (_5779)
            {
                uint _1581 = _384.x;
                uint _1582 = _384.y;
                vec4 _1593 = texelFetch(_15, ivec2(uvec2(min(max((_1581 + _1517), _1581), ((_1581 + 4294967295u) + _373)), min(max((_1582 + _1518), _1582), ((_1582 + 4294967295u) + _374)))), int(0u));
                _1601 = _32._m0[5u].x * _1593.x;
                _1602 = _32._m0[5u].y * _1593.y;
                _1603 = 0.0;
            }
            else
            {
                _1601 = _5790;
                _1602 = _5792;
                _1603 = _5794;
            }
            bool _1604 = _1232 >= _660;
            bool _1605 = _659 || _1604;
            float _1638;
            float _1639;
            float _1640;
            if (_1605)
            {
                _1638 = 0.0;
                _1639 = 0.0;
                _1640 = 0.0;
            }
            else
            {
                float _1618 = float(int(_307));
                float _1619 = float(int(_308));
                vec4 _1633 = textureLod(sampler2D(_13, _49), vec2(spvNMin(spvNMax((_299 + _1618) + ((_654 * _1601) * _32._m0[6u].z), _1618 + 0.50010001659393310546875), float(int(_326)) + (-0.50010001659393310546875)) * _32._m0[10u].z, spvNMin(spvNMax((_1370 + _1619) + ((_654 * _1602) * _32._m0[6u].w), _1619 + 0.50010001659393310546875), float(int(_327)) + (-0.50010001659393310546875)) * _32._m0[10u].w), 0.0);
                _1638 = _1633.x;
                _1639 = _1633.y;
                _1640 = _1633.z;
            }
            uint _1641 = _308 + _1232;
            vec4 _1642 = texelFetch(_13, ivec2(uvec2(_699, _1641)), int(0u));
            float _1644 = _1642.x;
            float _1645 = _1642.y;
            float _1646 = _1642.z;
            vec4 _1648 = textureLod(sampler2D(_13, _49), vec2(_32._m0[10u].z * spvNMin(spvNMax(((_32._m0[11u].w * ((((unpackHalf2x16(_1279).x * _1291) + (unpackHalf2x16(_1251).x * _1264)) + (unpackHalf2x16(_1314).x * _1326)) + (unpackHalf2x16(_1345).x * _1357))) + _299) + _309, _333), _330), _32._m0[10u].w * spvNMin(spvNMax(((_32._m0[11u].w * ((((unpackHalf2x16(_1279 >> 16u).x * _1291) + (unpackHalf2x16(_1251 >> 16u).x * _1264)) + (unpackHalf2x16(_1314 >> 16u).x * _1326)) + (unpackHalf2x16(_1345 >> 16u).x * _1357))) + _1370) + _310, _335), _332)), 0.0);
            float _1653 = spvNClamp(_1648.x, 0.0, 1.0);
            float _1654 = spvNClamp(_1648.y, 0.0, 1.0);
            float _1655 = spvNClamp(_1648.z, 0.0, 1.0);
            float _1686;
            float _1687;
            float _1688;
            if (_1605)
            {
                _1686 = 0.0;
                _1687 = 0.0;
                _1688 = 0.0;
            }
            else
            {
                float _1666 = float(int(_318));
                float _1667 = float(int(_319));
                vec4 _1681 = textureLod(sampler2D(_14, _49), vec2(spvNMin(spvNMax((_299 + _1666) - (_32._m0[6u].z * _1601), _1666 + 0.50010001659393310546875), float(int(_349)) + (-0.50010001659393310546875)) * _32._m0[11u].x, spvNMin(spvNMax((_1370 + _1667) - (_32._m0[6u].w * _1602), _1667 + 0.50010001659393310546875), float(int(_350)) + (-0.50010001659393310546875)) * _32._m0[11u].y), 0.0);
                _1686 = _1681.x;
                _1687 = _1681.y;
                _1688 = _1681.z;
            }
            uint _1689 = _319 + _1232;
            vec4 _1690 = texelFetch(_14, ivec2(uvec2(_748, _1689)), int(0u));
            float _1692 = _1690.x;
            float _1693 = _1690.y;
            float _1694 = _1690.z;
            vec4 _1696 = textureLod(sampler2D(_14, _49), vec2(_32._m0[11u].x * spvNMin(spvNMax(((_32._m0[11u].w * ((((unpackHalf2x16(_1280).x * _1291) + (unpackHalf2x16(_1252).x * _1264)) + (unpackHalf2x16(_1315).x * _1326)) + (unpackHalf2x16(_1346).x * _1357))) + _299) + _320, _355), _353), _32._m0[11u].y * spvNMin(spvNMax(((_32._m0[11u].w * ((((unpackHalf2x16(_1280 >> 16u).x * _1291) + (unpackHalf2x16(_1252 >> 16u).x * _1264)) + (unpackHalf2x16(_1315 >> 16u).x * _1326)) + (unpackHalf2x16(_1346 >> 16u).x * _1357))) + _1370) + _321, _356), _354)), 0.0);
            float _1701 = spvNClamp(_1696.x, 0.0, 1.0);
            float _1702 = spvNClamp(_1696.y, 0.0, 1.0);
            float _1703 = spvNClamp(_1696.z, 0.0, 1.0);
            uint _1704 = _1240 + _771;
            uint _1707 = ByteAddressMask(_1704 * 2u, 4u);
            uvec2 _1713 = uvec2(texelFetch(_8, int(_1707)).x, texelFetch(_8, int(_1707 + 1u)).x);
            uint _1714 = _1713.x;
            uint _1715 = _1713.y;
            float _1726 = _1263 * _794;
            uint _1731 = _1240 + _802;
            uint _1734 = ByteAddressMask(_1731 * 2u, 4u);
            uvec2 _1740 = uvec2(texelFetch(_8, int(_1734)).x, texelFetch(_8, int(_1734 + 1u)).x);
            uint _1741 = _1740.x;
            uint _1742 = _1740.y;
            float _1753 = _1263 * _767;
            uint _1762 = _1303 + _771;
            uint _1765 = ByteAddressMask(_1762 * 2u, 4u);
            uvec2 _1771 = uvec2(texelFetch(_8, int(_1765)).x, texelFetch(_8, int(_1765 + 1u)).x);
            uint _1772 = _1771.x;
            uint _1773 = _1771.y;
            float _1784 = _794 * _1235;
            uint _1793 = _1303 + _802;
            uint _1796 = ByteAddressMask(_1793 * 2u, 4u);
            uvec2 _1802 = uvec2(texelFetch(_8, int(_1796)).x, texelFetch(_8, int(_1796 + 1u)).x);
            uint _1803 = _1802.x;
            uint _1804 = _1802.y;
            float _1815 = _1235 * _767;
            uint _1864 = _1422 + _951;
            uvec4 _1867 = texelFetch(_9, int(ByteAddressMask(_1864, 4u)));
            uint _1868 = _1867.x;
            float _1875;
            if (_1868 == 0u)
            {
                _1875 = (-1000.0) - texelFetch(_16, ivec2(uvec2(_927, _1397)), int(0u)).x;
            }
            else
            {
                _1875 = 1.0 - (float((_1868 >> 16u) & 32767u) * 3.0518509447574615478515625e-05);
            }
            uint _1877 = _1439 + _967;
            uvec4 _1880 = texelFetch(_9, int(ByteAddressMask(_1877, 4u)));
            uint _1881 = _1880.x;
            float _1888;
            if (_1881 == 0u)
            {
                _1888 = (-1000.0) - texelFetch(_16, ivec2(uvec2(_933, _1403)), int(0u)).x;
            }
            else
            {
                _1888 = 1.0 - (float((_1881 >> 16u) & 32767u) * 3.0518509447574615478515625e-05);
            }
            uint _1890 = _1439 + _983;
            uvec4 _1893 = texelFetch(_9, int(ByteAddressMask(_1890, 4u)));
            uint _1894 = _1893.x;
            float _1901;
            if (_1894 == 0u)
            {
                _1901 = (-1000.0) - texelFetch(_16, ivec2(uvec2(_939, _1403)), int(0u)).x;
            }
            else
            {
                _1901 = 1.0 - (float((_1894 >> 16u) & 32767u) * 3.0518509447574615478515625e-05);
            }
            uint _1903 = _1469 + _967;
            uvec4 _1906 = texelFetch(_9, int(ByteAddressMask(_1903, 4u)));
            uint _1907 = _1906.x;
            float _1914;
            if (_1907 == 0u)
            {
                _1914 = (-1000.0) - texelFetch(_16, ivec2(uvec2(_933, _1412)), int(0u)).x;
            }
            else
            {
                _1914 = 1.0 - (float((_1907 >> 16u) & 32767u) * 3.0518509447574615478515625e-05);
            }
            uint _1916 = _1469 + _983;
            uvec4 _1919 = texelFetch(_9, int(ByteAddressMask(_1916, 4u)));
            uint _1920 = _1919.x;
            float _1927;
            if (_1920 == 0u)
            {
                _1927 = (-1000.0) - texelFetch(_16, ivec2(uvec2(_939, _1412)), int(0u)).x;
            }
            else
            {
                _1927 = 1.0 - (float((_1920 >> 16u) & 32767u) * 3.0518509447574615478515625e-05);
            }
            float _1937 = spvNMax((-0.0) - _1888, (-0.0) - _1901);
            float _1938 = spvNMax((-0.0) - _1914, (-0.0) - _1927);
            bool _1939 = _1937 > _1938;
            bool _1943 = spvNMax(_1937, _1938) > ((-0.0) - _1875);
            uint _1950 = uint(min(int(uint(max(int((_1943 ? (_1939 ? ((_1888 < _1901) ? 4294967295u : 1u) : ((_1914 < _1927) ? 4294967295u : 1u)) : 0u) + _926), int(0u)))), int(_532)));
            uint _1951 = uint(min(int(uint(max(int((_1943 ? (_1939 ? 4294967295u : 1u) : 0u) + _1396), int(0u)))), int(_533)));
            uint _1953 = (_437 * _1951) + _1950;
            uvec4 _1956 = texelFetch(_9, int(ByteAddressMask(_1953, 4u)));
            uint _1957 = _1956.x;
            bool _5781;
            float _5784;
            float _5786;
            float _5788;
            if (_1957 == 0u)
            {
                _5784 = _5783;
                _5786 = _5783;
                _5788 = _5783;
                _5781 = true;
            }
            else
            {
                uint _1960 = _1953 + (_438 * _437);
                uvec4 _1963 = texelFetch(_9, int(ByteAddressMask(_1960, 4u)));
                uint _1964 = _1963.x;
                vec2 _1965 = unpackHalf2x16(_1957);
                float _1966 = _1965.x;
                float _1970;
                if (_1964 == 0u)
                {
                    _1970 = 0.0;
                }
                else
                {
                    _1970 = unpackHalf2x16(_1964).x;
                }
                float _1989 = spvNClamp(((spvNMax(abs(((_900 * 2.0) * _32._m0[2u].z) + (-1.0)), abs(((_1370 * 2.0) * _32._m0[2u].w) + (-1.0))) + (-0.800000011920928955078125)) * 5.000000476837158203125) + 0.25, 0.0, 1.0) * 0.099000036716461181640625;
                float _5782;
                float _5785;
                float _5787;
                bool _5810;
                if (!((1.0 - spvNClamp((((-0.89999997615814208984375) - _1989) + spvNMax(abs(((_32._m0[2u].z * 2.0) * (_900 - (_32._m0[6u].z * _1966))) + (-1.0)), abs(((_32._m0[2u].w * 2.0) * (_1370 - (_32._m0[6u].w * _1970))) + (-1.0)))) / (0.10000002384185791015625 - _1989), 0.0, 1.0)) >= texelFetch(_17, ivec2(uvec2(_764 & 31u, _1232 & 31u)), int(0u)).x))
                {
                    _5782 = _5783;
                    _5785 = _5783;
                    _5787 = _5783;
                    _5810 = true;
                }
                else
                {
                    _5782 = _1966;
                    _5785 = _1970;
                    _5787 = 1.0;
                    _5810 = false;
                }
                _5784 = _5782;
                _5786 = _5785;
                _5788 = _5787;
                _5781 = _5810;
            }
            float _2034;
            float _2035;
            float _2036;
            if (_5781)
            {
                uint _2014 = _384.x;
                uint _2015 = _384.y;
                vec4 _2026 = texelFetch(_15, ivec2(uvec2(min(max((_2014 + _1950), _2014), ((_2014 + 4294967295u) + _373)), min(max((_2015 + _1951), _2015), ((_2015 + 4294967295u) + _374)))), int(0u));
                _2034 = _32._m0[5u].x * _2026.x;
                _2035 = _32._m0[5u].y * _2026.y;
                _2036 = 0.0;
            }
            else
            {
                _2034 = _5784;
                _2035 = _5786;
                _2036 = _5788;
            }
            bool _2037 = _1132 || _1604;
            float _2070;
            float _2071;
            float _2072;
            if (_2037)
            {
                _2070 = 0.0;
                _2071 = 0.0;
                _2072 = 0.0;
            }
            else
            {
                float _2050 = float(int(_307));
                float _2051 = float(int(_308));
                vec4 _2065 = textureLod(sampler2D(_13, _49), vec2(spvNMin(spvNMax((_900 + _2050) + ((_654 * _2034) * _32._m0[6u].z), _2050 + 0.50010001659393310546875), float(int(_326)) + (-0.50010001659393310546875)) * _32._m0[10u].z, spvNMin(spvNMax((_1370 + _2051) + ((_654 * _2035) * _32._m0[6u].w), _2051 + 0.50010001659393310546875), float(int(_327)) + (-0.50010001659393310546875)) * _32._m0[10u].w), 0.0);
                _2070 = _2065.x;
                _2071 = _2065.y;
                _2072 = _2065.z;
            }
            vec4 _2073 = texelFetch(_13, ivec2(uvec2(_1169, _1641)), int(0u));
            float _2075 = _2073.x;
            float _2076 = _2073.y;
            float _2077 = _2073.z;
            vec4 _2079 = textureLod(sampler2D(_13, _49), vec2(_32._m0[10u].z * spvNMin(spvNMax(((_32._m0[11u].w * ((((unpackHalf2x16(_1741).x * _1753) + (unpackHalf2x16(_1714).x * _1726)) + (unpackHalf2x16(_1772).x * _1784)) + (unpackHalf2x16(_1803).x * _1815))) + _900) + _309, _333), _330), _32._m0[10u].w * spvNMin(spvNMax(((_32._m0[11u].w * ((((unpackHalf2x16(_1741 >> 16u).x * _1753) + (unpackHalf2x16(_1714 >> 16u).x * _1726)) + (unpackHalf2x16(_1772 >> 16u).x * _1784)) + (unpackHalf2x16(_1803 >> 16u).x * _1815))) + _1370) + _310, _335), _332)), 0.0);
            float _2084 = spvNClamp(_2079.x, 0.0, 1.0);
            float _2085 = spvNClamp(_2079.y, 0.0, 1.0);
            float _2086 = spvNClamp(_2079.z, 0.0, 1.0);
            float _2117;
            float _2118;
            float _2119;
            if (_2037)
            {
                _2117 = 0.0;
                _2118 = 0.0;
                _2119 = 0.0;
            }
            else
            {
                float _2097 = float(int(_318));
                float _2098 = float(int(_319));
                vec4 _2112 = textureLod(sampler2D(_14, _49), vec2(spvNMin(spvNMax((_900 + _2097) - (_32._m0[6u].z * _2034), _2097 + 0.50010001659393310546875), float(int(_349)) + (-0.50010001659393310546875)) * _32._m0[11u].x, spvNMin(spvNMax((_1370 + _2098) - (_32._m0[6u].w * _2035), _2098 + 0.50010001659393310546875), float(int(_350)) + (-0.50010001659393310546875)) * _32._m0[11u].y), 0.0);
                _2117 = _2112.x;
                _2118 = _2112.y;
                _2119 = _2112.z;
            }
            vec4 _2120 = texelFetch(_14, ivec2(uvec2(_1217, _1689)), int(0u));
            float _2122 = _2120.x;
            float _2123 = _2120.y;
            float _2124 = _2120.z;
            vec4 _2126 = textureLod(sampler2D(_14, _49), vec2(_32._m0[11u].x * spvNMin(spvNMax(((_32._m0[11u].w * ((((unpackHalf2x16(_1742).x * _1753) + (unpackHalf2x16(_1715).x * _1726)) + (unpackHalf2x16(_1773).x * _1784)) + (unpackHalf2x16(_1804).x * _1815))) + _900) + _320, _355), _353), _32._m0[11u].y * spvNMin(spvNMax(((_32._m0[11u].w * ((((unpackHalf2x16(_1742 >> 16u).x * _1753) + (unpackHalf2x16(_1715 >> 16u).x * _1726)) + (unpackHalf2x16(_1773 >> 16u).x * _1784)) + (unpackHalf2x16(_1804 >> 16u).x * _1815))) + _1370) + _321, _356), _354)), 0.0);
            float _2131 = spvNClamp(_2126.x, 0.0, 1.0);
            float _2132 = spvNClamp(_2126.y, 0.0, 1.0);
            float _2133 = spvNClamp(_2126.z, 0.0, 1.0);
            imageStore(_23, ivec2(uvec2(_109, _110)), vec4(_712, _713, _714, 0.0));
            imageStore(_24, ivec2(uvec2(_109, _110)), vec4(_761, _762, _763, 0.0));
            imageStore(_25, ivec2(uvec2(_109, _110)), vec4(_696, _697, _698, 0.0));
            imageStore(_26, ivec2(uvec2(_109, _110)), vec4(_745, _746, _747, 0.0));
            imageStore(_23, ivec2(uvec2(_764, _110)), vec4(_1181, _1182, _1183, 0.0));
            imageStore(_24, ivec2(uvec2(_764, _110)), vec4(_1229, _1230, _1231, 0.0));
            imageStore(_25, ivec2(uvec2(_764, _110)), vec4(_1166, _1167, _1168, 0.0));
            imageStore(_26, ivec2(uvec2(_764, _110)), vec4(_1214, _1215, _1216, 0.0));
            imageStore(_23, ivec2(uvec2(_109, _1232)), vec4(_1653, _1654, _1655, 0.0));
            imageStore(_24, ivec2(uvec2(_109, _1232)), vec4(_1701, _1702, _1703, 0.0));
            imageStore(_25, ivec2(uvec2(_109, _1232)), vec4(_1638, _1639, _1640, 0.0));
            imageStore(_26, ivec2(uvec2(_109, _1232)), vec4(_1686, _1687, _1688, 0.0));
            imageStore(_23, ivec2(uvec2(_764, _1232)), vec4(_2084, _2085, _2086, 0.0));
            imageStore(_24, ivec2(uvec2(_764, _1232)), vec4(_2131, _2132, _2133, 0.0));
            imageStore(_25, ivec2(uvec2(_764, _1232)), vec4(_2070, _2071, _2072, 0.0));
            imageStore(_26, ivec2(uvec2(_764, _1232)), vec4(_2117, _2118, _2119, 0.0));
            bool _2170 = floatBitsToUint(_32._m0[12u]).x == 1u;
            float _2216;
            float _2217;
            float _2218;
            if (_2170)
            {
                float _2178 = exp2(log2(_696) * 0.0126833133399486541748046875);
                float _2179 = exp2(log2(_697) * 0.0126833133399486541748046875);
                float _2180 = exp2(log2(_698) * 0.0126833133399486541748046875);
                _2216 = spvNMin(exp2(log2(spvNMax(_2178 + (-0.8359375), 0.0) / (18.8515625 - (_2178 * 18.6875))) * 2.8533611297607421875) * 4.589730739593505859375, 1.0);
                _2217 = spvNMin(exp2(log2(spvNMax(_2179 + (-0.8359375), 0.0) / (18.8515625 - (_2179 * 18.6875))) * 2.8533611297607421875) * 4.589730739593505859375, 1.0);
                _2218 = spvNMin(exp2(log2(spvNMax(_2180 + (-0.8359375), 0.0) / (18.8515625 - (_2180 * 18.6875))) * 2.8533611297607421875) * 4.589730739593505859375, 1.0);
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
                float _2225 = exp2(log2(_745) * 0.0126833133399486541748046875);
                float _2226 = exp2(log2(_746) * 0.0126833133399486541748046875);
                float _2227 = exp2(log2(_747) * 0.0126833133399486541748046875);
                _2258 = spvNMin(exp2(log2(spvNMax(_2225 + (-0.8359375), 0.0) / (18.8515625 - (_2225 * 18.6875))) * 2.8533611297607421875) * 4.589730739593505859375, 1.0);
                _2259 = spvNMin(exp2(log2(spvNMax(_2226 + (-0.8359375), 0.0) / (18.8515625 - (_2226 * 18.6875))) * 2.8533611297607421875) * 4.589730739593505859375, 1.0);
                _2260 = spvNMin(exp2(log2(spvNMax(_2227 + (-0.8359375), 0.0) / (18.8515625 - (_2227 * 18.6875))) * 2.8533611297607421875) * 4.589730739593505859375, 1.0);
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
                float _2267 = exp2(log2(_712) * 0.0126833133399486541748046875);
                float _2268 = exp2(log2(_713) * 0.0126833133399486541748046875);
                float _2269 = exp2(log2(_714) * 0.0126833133399486541748046875);
                _2300 = spvNMin(exp2(log2(spvNMax(_2267 + (-0.8359375), 0.0) / (18.8515625 - (_2267 * 18.6875))) * 2.8533611297607421875) * 4.589730739593505859375, 1.0);
                _2301 = spvNMin(exp2(log2(spvNMax(_2268 + (-0.8359375), 0.0) / (18.8515625 - (_2268 * 18.6875))) * 2.8533611297607421875) * 4.589730739593505859375, 1.0);
                _2302 = spvNMin(exp2(log2(spvNMax(_2269 + (-0.8359375), 0.0) / (18.8515625 - (_2269 * 18.6875))) * 2.8533611297607421875) * 4.589730739593505859375, 1.0);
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
                float _2309 = exp2(log2(_761) * 0.0126833133399486541748046875);
                float _2310 = exp2(log2(_762) * 0.0126833133399486541748046875);
                float _2311 = exp2(log2(_763) * 0.0126833133399486541748046875);
                _2342 = spvNMin(exp2(log2(spvNMax(_2309 + (-0.8359375), 0.0) / (18.8515625 - (_2309 * 18.6875))) * 2.8533611297607421875) * 4.589730739593505859375, 1.0);
                _2343 = spvNMin(exp2(log2(spvNMax(_2310 + (-0.8359375), 0.0) / (18.8515625 - (_2310 * 18.6875))) * 2.8533611297607421875) * 4.589730739593505859375, 1.0);
                _2344 = spvNMin(exp2(log2(spvNMax(_2311 + (-0.8359375), 0.0) / (18.8515625 - (_2311 * 18.6875))) * 2.8533611297607421875) * 4.589730739593505859375, 1.0);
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
                float _2351 = exp2(log2(_703) * 0.0126833133399486541748046875);
                float _2352 = exp2(log2(_704) * 0.0126833133399486541748046875);
                float _2353 = exp2(log2(_705) * 0.0126833133399486541748046875);
                _2384 = spvNMin(exp2(log2(spvNMax(_2351 + (-0.8359375), 0.0) / (18.8515625 - (_2351 * 18.6875))) * 2.8533611297607421875) * 4.589730739593505859375, 1.0);
                _2385 = spvNMin(exp2(log2(spvNMax(_2352 + (-0.8359375), 0.0) / (18.8515625 - (_2352 * 18.6875))) * 2.8533611297607421875) * 4.589730739593505859375, 1.0);
                _2386 = spvNMin(exp2(log2(spvNMax(_2353 + (-0.8359375), 0.0) / (18.8515625 - (_2353 * 18.6875))) * 2.8533611297607421875) * 4.589730739593505859375, 1.0);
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
                float _2393 = exp2(log2(_752) * 0.0126833133399486541748046875);
                float _2394 = exp2(log2(_753) * 0.0126833133399486541748046875);
                float _2395 = exp2(log2(_754) * 0.0126833133399486541748046875);
                _2426 = spvNMin(exp2(log2(spvNMax(_2393 + (-0.8359375), 0.0) / (18.8515625 - (_2393 * 18.6875))) * 2.8533611297607421875) * 4.589730739593505859375, 1.0);
                _2427 = spvNMin(exp2(log2(spvNMax(_2394 + (-0.8359375), 0.0) / (18.8515625 - (_2394 * 18.6875))) * 2.8533611297607421875) * 4.589730739593505859375, 1.0);
                _2428 = spvNMin(exp2(log2(spvNMax(_2395 + (-0.8359375), 0.0) / (18.8515625 - (_2395 * 18.6875))) * 2.8533611297607421875) * 4.589730739593505859375, 1.0);
            }
            else
            {
                _2426 = _752;
                _2427 = _753;
                _2428 = _754;
            }
            uint _2455 = uint(min(int(uint(max(int(uint(int(spvNMin(spvNMax(_2216, 0.0), 1.0) * 255.0)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _2457 = uint(min(int(uint(max(int(uint(int(spvNMin(spvNMax(_2217, 0.0), 1.0) * 255.0)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _2458 = uint(min(int(uint(max(int(uint(int(spvNMin(spvNMax(_2218, 0.0), 1.0) * 255.0)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _2459 = uint(min(int(uint(max(int(uint(int(spvNMin(spvNMax(_2258, 0.0), 1.0) * 255.0)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _2484 = uint(min(int(uint(max(int(uint(int(spvNMin(spvNMax(_2259, 0.0), 1.0) * 255.0)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _2485 = uint(min(int(uint(max(int(uint(int(spvNMin(spvNMax(_2260, 0.0), 1.0) * 255.0)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _2486 = uint(min(int(uint(max(int(uint(int(spvNMin(spvNMax(_2300, 0.0), 1.0) * 255.0)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _2487 = uint(min(int(uint(max(int(uint(int(spvNMin(spvNMax(_2301, 0.0), 1.0) * 255.0)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _2512 = uint(min(int(uint(max(int(uint(int(spvNMin(spvNMax(_2302, 0.0), 1.0) * 255.0)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _2513 = uint(min(int(uint(max(int(uint(int(spvNMin(spvNMax(_2342, 0.0), 1.0) * 255.0)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _2514 = uint(min(int(uint(max(int(uint(int(spvNMin(spvNMax(_2343, 0.0), 1.0) * 255.0)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _2515 = uint(min(int(uint(max(int(uint(int(spvNMin(spvNMax(_2344, 0.0), 1.0) * 255.0)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _2540 = uint(min(int(uint(max(int(uint(int(spvNMin(spvNMax(_648, 0.0), 1.0) * 255.0)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _2541 = uint(min(int(uint(max(int(uint(int(spvNMin(spvNMax(_2384, 0.0), 1.0) * 255.0)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _2542 = uint(min(int(uint(max(int(uint(int(spvNMin(spvNMax(_2385, 0.0), 1.0) * 255.0)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _2543 = uint(min(int(uint(max(int(uint(int(spvNMin(spvNMax(_2386, 0.0), 1.0) * 255.0)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _2562 = uint(min(int(uint(max(int(uint(int(spvNMin(spvNMax(_2426, 0.0), 1.0) * 255.0)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _2563 = uint(min(int(uint(max(int(uint(int(spvNMin(spvNMax(_2427, 0.0), 1.0) * 255.0)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _2564 = uint(min(int(uint(max(int(uint(int(spvNMin(spvNMax(_2428, 0.0), 1.0) * 255.0)) + 4294967168u), int(4294967168u)))), int(127u)));
            float _2680;
            float _2681;
            float _2682;
            if (_2170)
            {
                float _2647 = exp2(log2(_1166) * 0.0126833133399486541748046875);
                float _2648 = exp2(log2(_1167) * 0.0126833133399486541748046875);
                float _2649 = exp2(log2(_1168) * 0.0126833133399486541748046875);
                _2680 = spvNMin(exp2(log2(spvNMax(_2647 + (-0.8359375), 0.0) / (18.8515625 - (_2647 * 18.6875))) * 2.8533611297607421875) * 4.589730739593505859375, 1.0);
                _2681 = spvNMin(exp2(log2(spvNMax(_2648 + (-0.8359375), 0.0) / (18.8515625 - (_2648 * 18.6875))) * 2.8533611297607421875) * 4.589730739593505859375, 1.0);
                _2682 = spvNMin(exp2(log2(spvNMax(_2649 + (-0.8359375), 0.0) / (18.8515625 - (_2649 * 18.6875))) * 2.8533611297607421875) * 4.589730739593505859375, 1.0);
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
                float _2689 = exp2(log2(_1214) * 0.0126833133399486541748046875);
                float _2690 = exp2(log2(_1215) * 0.0126833133399486541748046875);
                float _2691 = exp2(log2(_1216) * 0.0126833133399486541748046875);
                _2722 = spvNMin(exp2(log2(spvNMax(_2689 + (-0.8359375), 0.0) / (18.8515625 - (_2689 * 18.6875))) * 2.8533611297607421875) * 4.589730739593505859375, 1.0);
                _2723 = spvNMin(exp2(log2(spvNMax(_2690 + (-0.8359375), 0.0) / (18.8515625 - (_2690 * 18.6875))) * 2.8533611297607421875) * 4.589730739593505859375, 1.0);
                _2724 = spvNMin(exp2(log2(spvNMax(_2691 + (-0.8359375), 0.0) / (18.8515625 - (_2691 * 18.6875))) * 2.8533611297607421875) * 4.589730739593505859375, 1.0);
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
                float _2731 = exp2(log2(_1181) * 0.0126833133399486541748046875);
                float _2732 = exp2(log2(_1182) * 0.0126833133399486541748046875);
                float _2733 = exp2(log2(_1183) * 0.0126833133399486541748046875);
                _2764 = spvNMin(exp2(log2(spvNMax(_2731 + (-0.8359375), 0.0) / (18.8515625 - (_2731 * 18.6875))) * 2.8533611297607421875) * 4.589730739593505859375, 1.0);
                _2765 = spvNMin(exp2(log2(spvNMax(_2732 + (-0.8359375), 0.0) / (18.8515625 - (_2732 * 18.6875))) * 2.8533611297607421875) * 4.589730739593505859375, 1.0);
                _2766 = spvNMin(exp2(log2(spvNMax(_2733 + (-0.8359375), 0.0) / (18.8515625 - (_2733 * 18.6875))) * 2.8533611297607421875) * 4.589730739593505859375, 1.0);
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
                float _2773 = exp2(log2(_1229) * 0.0126833133399486541748046875);
                float _2774 = exp2(log2(_1230) * 0.0126833133399486541748046875);
                float _2775 = exp2(log2(_1231) * 0.0126833133399486541748046875);
                _2806 = spvNMin(exp2(log2(spvNMax(_2773 + (-0.8359375), 0.0) / (18.8515625 - (_2773 * 18.6875))) * 2.8533611297607421875) * 4.589730739593505859375, 1.0);
                _2807 = spvNMin(exp2(log2(spvNMax(_2774 + (-0.8359375), 0.0) / (18.8515625 - (_2774 * 18.6875))) * 2.8533611297607421875) * 4.589730739593505859375, 1.0);
                _2808 = spvNMin(exp2(log2(spvNMax(_2775 + (-0.8359375), 0.0) / (18.8515625 - (_2775 * 18.6875))) * 2.8533611297607421875) * 4.589730739593505859375, 1.0);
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
                float _2815 = exp2(log2(_1172) * 0.0126833133399486541748046875);
                float _2816 = exp2(log2(_1173) * 0.0126833133399486541748046875);
                float _2817 = exp2(log2(_1174) * 0.0126833133399486541748046875);
                _2848 = spvNMin(exp2(log2(spvNMax(_2815 + (-0.8359375), 0.0) / (18.8515625 - (_2815 * 18.6875))) * 2.8533611297607421875) * 4.589730739593505859375, 1.0);
                _2849 = spvNMin(exp2(log2(spvNMax(_2816 + (-0.8359375), 0.0) / (18.8515625 - (_2816 * 18.6875))) * 2.8533611297607421875) * 4.589730739593505859375, 1.0);
                _2850 = spvNMin(exp2(log2(spvNMax(_2817 + (-0.8359375), 0.0) / (18.8515625 - (_2817 * 18.6875))) * 2.8533611297607421875) * 4.589730739593505859375, 1.0);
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
                float _2857 = exp2(log2(_1220) * 0.0126833133399486541748046875);
                float _2858 = exp2(log2(_1221) * 0.0126833133399486541748046875);
                float _2859 = exp2(log2(_1222) * 0.0126833133399486541748046875);
                _2890 = spvNMin(exp2(log2(spvNMax(_2857 + (-0.8359375), 0.0) / (18.8515625 - (_2857 * 18.6875))) * 2.8533611297607421875) * 4.589730739593505859375, 1.0);
                _2891 = spvNMin(exp2(log2(spvNMax(_2858 + (-0.8359375), 0.0) / (18.8515625 - (_2858 * 18.6875))) * 2.8533611297607421875) * 4.589730739593505859375, 1.0);
                _2892 = spvNMin(exp2(log2(spvNMax(_2859 + (-0.8359375), 0.0) / (18.8515625 - (_2859 * 18.6875))) * 2.8533611297607421875) * 4.589730739593505859375, 1.0);
            }
            else
            {
                _2890 = _1220;
                _2891 = _1221;
                _2892 = _1222;
            }
            uint _2917 = uint(min(int(uint(max(int(uint(int(spvNMin(spvNMax(_2680, 0.0), 1.0) * 255.0)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _2918 = uint(min(int(uint(max(int(uint(int(spvNMin(spvNMax(_2681, 0.0), 1.0) * 255.0)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _2919 = uint(min(int(uint(max(int(uint(int(spvNMin(spvNMax(_2682, 0.0), 1.0) * 255.0)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _2920 = uint(min(int(uint(max(int(uint(int(spvNMin(spvNMax(_2722, 0.0), 1.0) * 255.0)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _2945 = uint(min(int(uint(max(int(uint(int(spvNMin(spvNMax(_2723, 0.0), 1.0) * 255.0)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _2946 = uint(min(int(uint(max(int(uint(int(spvNMin(spvNMax(_2724, 0.0), 1.0) * 255.0)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _2947 = uint(min(int(uint(max(int(uint(int(spvNMin(spvNMax(_2764, 0.0), 1.0) * 255.0)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _2948 = uint(min(int(uint(max(int(uint(int(spvNMin(spvNMax(_2765, 0.0), 1.0) * 255.0)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _2973 = uint(min(int(uint(max(int(uint(int(spvNMin(spvNMax(_2766, 0.0), 1.0) * 255.0)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _2974 = uint(min(int(uint(max(int(uint(int(spvNMin(spvNMax(_2806, 0.0), 1.0) * 255.0)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _2975 = uint(min(int(uint(max(int(uint(int(spvNMin(spvNMax(_2807, 0.0), 1.0) * 255.0)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _2976 = uint(min(int(uint(max(int(uint(int(spvNMin(spvNMax(_2808, 0.0), 1.0) * 255.0)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _3001 = uint(min(int(uint(max(int(uint(int(spvNMin(spvNMax(_1131, 0.0), 1.0) * 255.0)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _3002 = uint(min(int(uint(max(int(uint(int(spvNMin(spvNMax(_2848, 0.0), 1.0) * 255.0)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _3003 = uint(min(int(uint(max(int(uint(int(spvNMin(spvNMax(_2849, 0.0), 1.0) * 255.0)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _3004 = uint(min(int(uint(max(int(uint(int(spvNMin(spvNMax(_2850, 0.0), 1.0) * 255.0)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _3023 = uint(min(int(uint(max(int(uint(int(spvNMin(spvNMax(_2890, 0.0), 1.0) * 255.0)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _3024 = uint(min(int(uint(max(int(uint(int(spvNMin(spvNMax(_2891, 0.0), 1.0) * 255.0)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _3025 = uint(min(int(uint(max(int(uint(int(spvNMin(spvNMax(_2892, 0.0), 1.0) * 255.0)) + 4294967168u), int(4294967168u)))), int(127u)));
            float _3179;
            float _3180;
            float _3181;
            if (_2170)
            {
                float _3146 = exp2(log2(_1638) * 0.0126833133399486541748046875);
                float _3147 = exp2(log2(_1639) * 0.0126833133399486541748046875);
                float _3148 = exp2(log2(_1640) * 0.0126833133399486541748046875);
                _3179 = spvNMin(exp2(log2(spvNMax(_3146 + (-0.8359375), 0.0) / (18.8515625 - (_3146 * 18.6875))) * 2.8533611297607421875) * 4.589730739593505859375, 1.0);
                _3180 = spvNMin(exp2(log2(spvNMax(_3147 + (-0.8359375), 0.0) / (18.8515625 - (_3147 * 18.6875))) * 2.8533611297607421875) * 4.589730739593505859375, 1.0);
                _3181 = spvNMin(exp2(log2(spvNMax(_3148 + (-0.8359375), 0.0) / (18.8515625 - (_3148 * 18.6875))) * 2.8533611297607421875) * 4.589730739593505859375, 1.0);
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
                float _3188 = exp2(log2(_1686) * 0.0126833133399486541748046875);
                float _3189 = exp2(log2(_1687) * 0.0126833133399486541748046875);
                float _3190 = exp2(log2(_1688) * 0.0126833133399486541748046875);
                _3221 = spvNMin(exp2(log2(spvNMax(_3188 + (-0.8359375), 0.0) / (18.8515625 - (_3188 * 18.6875))) * 2.8533611297607421875) * 4.589730739593505859375, 1.0);
                _3222 = spvNMin(exp2(log2(spvNMax(_3189 + (-0.8359375), 0.0) / (18.8515625 - (_3189 * 18.6875))) * 2.8533611297607421875) * 4.589730739593505859375, 1.0);
                _3223 = spvNMin(exp2(log2(spvNMax(_3190 + (-0.8359375), 0.0) / (18.8515625 - (_3190 * 18.6875))) * 2.8533611297607421875) * 4.589730739593505859375, 1.0);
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
                float _3230 = exp2(log2(_1653) * 0.0126833133399486541748046875);
                float _3231 = exp2(log2(_1654) * 0.0126833133399486541748046875);
                float _3232 = exp2(log2(_1655) * 0.0126833133399486541748046875);
                _3263 = spvNMin(exp2(log2(spvNMax(_3230 + (-0.8359375), 0.0) / (18.8515625 - (_3230 * 18.6875))) * 2.8533611297607421875) * 4.589730739593505859375, 1.0);
                _3264 = spvNMin(exp2(log2(spvNMax(_3231 + (-0.8359375), 0.0) / (18.8515625 - (_3231 * 18.6875))) * 2.8533611297607421875) * 4.589730739593505859375, 1.0);
                _3265 = spvNMin(exp2(log2(spvNMax(_3232 + (-0.8359375), 0.0) / (18.8515625 - (_3232 * 18.6875))) * 2.8533611297607421875) * 4.589730739593505859375, 1.0);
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
                float _3272 = exp2(log2(_1701) * 0.0126833133399486541748046875);
                float _3273 = exp2(log2(_1702) * 0.0126833133399486541748046875);
                float _3274 = exp2(log2(_1703) * 0.0126833133399486541748046875);
                _3305 = spvNMin(exp2(log2(spvNMax(_3272 + (-0.8359375), 0.0) / (18.8515625 - (_3272 * 18.6875))) * 2.8533611297607421875) * 4.589730739593505859375, 1.0);
                _3306 = spvNMin(exp2(log2(spvNMax(_3273 + (-0.8359375), 0.0) / (18.8515625 - (_3273 * 18.6875))) * 2.8533611297607421875) * 4.589730739593505859375, 1.0);
                _3307 = spvNMin(exp2(log2(spvNMax(_3274 + (-0.8359375), 0.0) / (18.8515625 - (_3274 * 18.6875))) * 2.8533611297607421875) * 4.589730739593505859375, 1.0);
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
                float _3314 = exp2(log2(_1644) * 0.0126833133399486541748046875);
                float _3315 = exp2(log2(_1645) * 0.0126833133399486541748046875);
                float _3316 = exp2(log2(_1646) * 0.0126833133399486541748046875);
                _3347 = spvNMin(exp2(log2(spvNMax(_3314 + (-0.8359375), 0.0) / (18.8515625 - (_3314 * 18.6875))) * 2.8533611297607421875) * 4.589730739593505859375, 1.0);
                _3348 = spvNMin(exp2(log2(spvNMax(_3315 + (-0.8359375), 0.0) / (18.8515625 - (_3315 * 18.6875))) * 2.8533611297607421875) * 4.589730739593505859375, 1.0);
                _3349 = spvNMin(exp2(log2(spvNMax(_3316 + (-0.8359375), 0.0) / (18.8515625 - (_3316 * 18.6875))) * 2.8533611297607421875) * 4.589730739593505859375, 1.0);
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
                float _3356 = exp2(log2(_1692) * 0.0126833133399486541748046875);
                float _3357 = exp2(log2(_1693) * 0.0126833133399486541748046875);
                float _3358 = exp2(log2(_1694) * 0.0126833133399486541748046875);
                _3389 = spvNMin(exp2(log2(spvNMax(_3356 + (-0.8359375), 0.0) / (18.8515625 - (_3356 * 18.6875))) * 2.8533611297607421875) * 4.589730739593505859375, 1.0);
                _3390 = spvNMin(exp2(log2(spvNMax(_3357 + (-0.8359375), 0.0) / (18.8515625 - (_3357 * 18.6875))) * 2.8533611297607421875) * 4.589730739593505859375, 1.0);
                _3391 = spvNMin(exp2(log2(spvNMax(_3358 + (-0.8359375), 0.0) / (18.8515625 - (_3358 * 18.6875))) * 2.8533611297607421875) * 4.589730739593505859375, 1.0);
            }
            else
            {
                _3389 = _1692;
                _3390 = _1693;
                _3391 = _1694;
            }
            uint _3416 = uint(min(int(uint(max(int(uint(int(spvNMin(spvNMax(_3179, 0.0), 1.0) * 255.0)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _3417 = uint(min(int(uint(max(int(uint(int(spvNMin(spvNMax(_3180, 0.0), 1.0) * 255.0)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _3418 = uint(min(int(uint(max(int(uint(int(spvNMin(spvNMax(_3181, 0.0), 1.0) * 255.0)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _3419 = uint(min(int(uint(max(int(uint(int(spvNMin(spvNMax(_3221, 0.0), 1.0) * 255.0)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _3444 = uint(min(int(uint(max(int(uint(int(spvNMin(spvNMax(_3222, 0.0), 1.0) * 255.0)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _3445 = uint(min(int(uint(max(int(uint(int(spvNMin(spvNMax(_3223, 0.0), 1.0) * 255.0)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _3446 = uint(min(int(uint(max(int(uint(int(spvNMin(spvNMax(_3263, 0.0), 1.0) * 255.0)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _3447 = uint(min(int(uint(max(int(uint(int(spvNMin(spvNMax(_3264, 0.0), 1.0) * 255.0)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _3472 = uint(min(int(uint(max(int(uint(int(spvNMin(spvNMax(_3265, 0.0), 1.0) * 255.0)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _3473 = uint(min(int(uint(max(int(uint(int(spvNMin(spvNMax(_3305, 0.0), 1.0) * 255.0)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _3474 = uint(min(int(uint(max(int(uint(int(spvNMin(spvNMax(_3306, 0.0), 1.0) * 255.0)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _3475 = uint(min(int(uint(max(int(uint(int(spvNMin(spvNMax(_3307, 0.0), 1.0) * 255.0)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _3500 = uint(min(int(uint(max(int(uint(int(spvNMin(spvNMax(_1603, 0.0), 1.0) * 255.0)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _3501 = uint(min(int(uint(max(int(uint(int(spvNMin(spvNMax(_3347, 0.0), 1.0) * 255.0)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _3502 = uint(min(int(uint(max(int(uint(int(spvNMin(spvNMax(_3348, 0.0), 1.0) * 255.0)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _3503 = uint(min(int(uint(max(int(uint(int(spvNMin(spvNMax(_3349, 0.0), 1.0) * 255.0)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _3522 = uint(min(int(uint(max(int(uint(int(spvNMin(spvNMax(_3389, 0.0), 1.0) * 255.0)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _3523 = uint(min(int(uint(max(int(uint(int(spvNMin(spvNMax(_3390, 0.0), 1.0) * 255.0)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _3524 = uint(min(int(uint(max(int(uint(int(spvNMin(spvNMax(_3391, 0.0), 1.0) * 255.0)) + 4294967168u), int(4294967168u)))), int(127u)));
            float _3678;
            float _3679;
            float _3680;
            if (_2170)
            {
                float _3645 = exp2(log2(_2070) * 0.0126833133399486541748046875);
                float _3646 = exp2(log2(_2071) * 0.0126833133399486541748046875);
                float _3647 = exp2(log2(_2072) * 0.0126833133399486541748046875);
                _3678 = spvNMin(exp2(log2(spvNMax(_3645 + (-0.8359375), 0.0) / (18.8515625 - (_3645 * 18.6875))) * 2.8533611297607421875) * 4.589730739593505859375, 1.0);
                _3679 = spvNMin(exp2(log2(spvNMax(_3646 + (-0.8359375), 0.0) / (18.8515625 - (_3646 * 18.6875))) * 2.8533611297607421875) * 4.589730739593505859375, 1.0);
                _3680 = spvNMin(exp2(log2(spvNMax(_3647 + (-0.8359375), 0.0) / (18.8515625 - (_3647 * 18.6875))) * 2.8533611297607421875) * 4.589730739593505859375, 1.0);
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
                float _3687 = exp2(log2(_2117) * 0.0126833133399486541748046875);
                float _3688 = exp2(log2(_2118) * 0.0126833133399486541748046875);
                float _3689 = exp2(log2(_2119) * 0.0126833133399486541748046875);
                _3720 = spvNMin(exp2(log2(spvNMax(_3687 + (-0.8359375), 0.0) / (18.8515625 - (_3687 * 18.6875))) * 2.8533611297607421875) * 4.589730739593505859375, 1.0);
                _3721 = spvNMin(exp2(log2(spvNMax(_3688 + (-0.8359375), 0.0) / (18.8515625 - (_3688 * 18.6875))) * 2.8533611297607421875) * 4.589730739593505859375, 1.0);
                _3722 = spvNMin(exp2(log2(spvNMax(_3689 + (-0.8359375), 0.0) / (18.8515625 - (_3689 * 18.6875))) * 2.8533611297607421875) * 4.589730739593505859375, 1.0);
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
                float _3729 = exp2(log2(_2084) * 0.0126833133399486541748046875);
                float _3730 = exp2(log2(_2085) * 0.0126833133399486541748046875);
                float _3731 = exp2(log2(_2086) * 0.0126833133399486541748046875);
                _3762 = spvNMin(exp2(log2(spvNMax(_3729 + (-0.8359375), 0.0) / (18.8515625 - (_3729 * 18.6875))) * 2.8533611297607421875) * 4.589730739593505859375, 1.0);
                _3763 = spvNMin(exp2(log2(spvNMax(_3730 + (-0.8359375), 0.0) / (18.8515625 - (_3730 * 18.6875))) * 2.8533611297607421875) * 4.589730739593505859375, 1.0);
                _3764 = spvNMin(exp2(log2(spvNMax(_3731 + (-0.8359375), 0.0) / (18.8515625 - (_3731 * 18.6875))) * 2.8533611297607421875) * 4.589730739593505859375, 1.0);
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
                float _3771 = exp2(log2(_2131) * 0.0126833133399486541748046875);
                float _3772 = exp2(log2(_2132) * 0.0126833133399486541748046875);
                float _3773 = exp2(log2(_2133) * 0.0126833133399486541748046875);
                _3804 = spvNMin(exp2(log2(spvNMax(_3771 + (-0.8359375), 0.0) / (18.8515625 - (_3771 * 18.6875))) * 2.8533611297607421875) * 4.589730739593505859375, 1.0);
                _3805 = spvNMin(exp2(log2(spvNMax(_3772 + (-0.8359375), 0.0) / (18.8515625 - (_3772 * 18.6875))) * 2.8533611297607421875) * 4.589730739593505859375, 1.0);
                _3806 = spvNMin(exp2(log2(spvNMax(_3773 + (-0.8359375), 0.0) / (18.8515625 - (_3773 * 18.6875))) * 2.8533611297607421875) * 4.589730739593505859375, 1.0);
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
                float _3813 = exp2(log2(_2075) * 0.0126833133399486541748046875);
                float _3814 = exp2(log2(_2076) * 0.0126833133399486541748046875);
                float _3815 = exp2(log2(_2077) * 0.0126833133399486541748046875);
                _3846 = spvNMin(exp2(log2(spvNMax(_3813 + (-0.8359375), 0.0) / (18.8515625 - (_3813 * 18.6875))) * 2.8533611297607421875) * 4.589730739593505859375, 1.0);
                _3847 = spvNMin(exp2(log2(spvNMax(_3814 + (-0.8359375), 0.0) / (18.8515625 - (_3814 * 18.6875))) * 2.8533611297607421875) * 4.589730739593505859375, 1.0);
                _3848 = spvNMin(exp2(log2(spvNMax(_3815 + (-0.8359375), 0.0) / (18.8515625 - (_3815 * 18.6875))) * 2.8533611297607421875) * 4.589730739593505859375, 1.0);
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
                float _3855 = exp2(log2(_2122) * 0.0126833133399486541748046875);
                float _3856 = exp2(log2(_2123) * 0.0126833133399486541748046875);
                float _3857 = exp2(log2(_2124) * 0.0126833133399486541748046875);
                _3888 = spvNMin(exp2(log2(spvNMax(_3855 + (-0.8359375), 0.0) / (18.8515625 - (_3855 * 18.6875))) * 2.8533611297607421875) * 4.589730739593505859375, 1.0);
                _3889 = spvNMin(exp2(log2(spvNMax(_3856 + (-0.8359375), 0.0) / (18.8515625 - (_3856 * 18.6875))) * 2.8533611297607421875) * 4.589730739593505859375, 1.0);
                _3890 = spvNMin(exp2(log2(spvNMax(_3857 + (-0.8359375), 0.0) / (18.8515625 - (_3857 * 18.6875))) * 2.8533611297607421875) * 4.589730739593505859375, 1.0);
            }
            else
            {
                _3888 = _2122;
                _3889 = _2123;
                _3890 = _2124;
            }
            uint _3915 = uint(min(int(uint(max(int(uint(int(spvNMin(spvNMax(_3678, 0.0), 1.0) * 255.0)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _3916 = uint(min(int(uint(max(int(uint(int(spvNMin(spvNMax(_3679, 0.0), 1.0) * 255.0)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _3917 = uint(min(int(uint(max(int(uint(int(spvNMin(spvNMax(_3680, 0.0), 1.0) * 255.0)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _3918 = uint(min(int(uint(max(int(uint(int(spvNMin(spvNMax(_3720, 0.0), 1.0) * 255.0)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _3943 = uint(min(int(uint(max(int(uint(int(spvNMin(spvNMax(_3721, 0.0), 1.0) * 255.0)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _3944 = uint(min(int(uint(max(int(uint(int(spvNMin(spvNMax(_3722, 0.0), 1.0) * 255.0)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _3945 = uint(min(int(uint(max(int(uint(int(spvNMin(spvNMax(_3762, 0.0), 1.0) * 255.0)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _3946 = uint(min(int(uint(max(int(uint(int(spvNMin(spvNMax(_3763, 0.0), 1.0) * 255.0)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _3971 = uint(min(int(uint(max(int(uint(int(spvNMin(spvNMax(_3764, 0.0), 1.0) * 255.0)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _3972 = uint(min(int(uint(max(int(uint(int(spvNMin(spvNMax(_3804, 0.0), 1.0) * 255.0)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _3973 = uint(min(int(uint(max(int(uint(int(spvNMin(spvNMax(_3805, 0.0), 1.0) * 255.0)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _3974 = uint(min(int(uint(max(int(uint(int(spvNMin(spvNMax(_3806, 0.0), 1.0) * 255.0)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _3999 = uint(min(int(uint(max(int(uint(int(spvNMin(spvNMax(_2036, 0.0), 1.0) * 255.0)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _4000 = uint(min(int(uint(max(int(uint(int(spvNMin(spvNMax(_3846, 0.0), 1.0) * 255.0)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _4001 = uint(min(int(uint(max(int(uint(int(spvNMin(spvNMax(_3847, 0.0), 1.0) * 255.0)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _4002 = uint(min(int(uint(max(int(uint(int(spvNMin(spvNMax(_3848, 0.0), 1.0) * 255.0)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _4021 = uint(min(int(uint(max(int(uint(int(spvNMin(spvNMax(_3888, 0.0), 1.0) * 255.0)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _4022 = uint(min(int(uint(max(int(uint(int(spvNMin(spvNMax(_3889, 0.0), 1.0) * 255.0)) + 4294967168u), int(4294967168u)))), int(127u)));
            uint _4023 = uint(min(int(uint(max(int(uint(int(spvNMin(spvNMax(_3890, 0.0), 1.0) * 255.0)) + 4294967168u), int(4294967168u)))), int(127u)));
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
            uvec4 _4141 = floatBitsToUint(_37._m0[0u]);
            uvec4 _4156 = floatBitsToUint(_37._m0[1u]);
            uvec4 _4171 = floatBitsToUint(_37._m0[2u]);
            uvec4 _4186 = floatBitsToUint(_37._m0[3u]);
            uvec4 _4201 = floatBitsToUint(_37._m0[4u]);
            uvec4 _4216 = floatBitsToUint(_37._m0[5u]);
            uvec4 _4231 = floatBitsToUint(_37._m0[6u]);
            uvec4 _4246 = floatBitsToUint(_37._m0[7u]);
            uvec4 _4261 = floatBitsToUint(_37._m0[8u]);
            uvec4 _4276 = floatBitsToUint(_37._m0[9u]);
            uvec4 _4291 = floatBitsToUint(_37._m0[10u]);
            uvec4 _4306 = floatBitsToUint(_37._m0[11u]);
            uvec4 _4321 = floatBitsToUint(_37._m0[12u]);
            uvec4 _4336 = floatBitsToUint(_37._m0[13u]);
            uvec4 _4352 = floatBitsToUint(_37._m0[14u]);
            uvec4 _4368 = floatBitsToUint(_37._m0[15u]);
            uvec4 _4383 = floatBitsToUint(_37._m0[16u]);
            uvec4 _4399 = floatBitsToUint(_37._m0[17u]);
            uvec4 _4415 = floatBitsToUint(_37._m0[18u]);
            uvec4 _4431 = floatBitsToUint(_37._m0[19u]);
            uvec4 _4447 = floatBitsToUint(_37._m0[20u]);
            uvec4 _4463 = floatBitsToUint(_37._m0[21u]);
            uvec4 _4479 = floatBitsToUint(_37._m0[22u]);
            uvec4 _4495 = floatBitsToUint(_37._m0[23u]);
            uvec4 _4510 = floatBitsToUint(_37._m0[24u]);
            uvec4 _4526 = floatBitsToUint(_37._m0[25u]);
            uvec4 _4542 = floatBitsToUint(_37._m0[26u]);
            uvec4 _4558 = floatBitsToUint(_37._m0[27u]);
            uvec4 _4574 = floatBitsToUint(_37._m0[28u]);
            uvec4 _4590 = floatBitsToUint(_37._m0[29u]);
            uvec4 _4605 = floatBitsToUint(_37._m0[30u]);
            uvec4 _4620 = floatBitsToUint(_37._m0[31u]);
            uvec4 _4636 = floatBitsToUint(_37._m0[32u]);
            uvec4 _4652 = floatBitsToUint(_37._m0[33u]);
            uvec4 _4668 = floatBitsToUint(_37._m0[34u]);
            uvec4 _4684 = floatBitsToUint(_37._m0[35u]);
            uvec4 _4700 = floatBitsToUint(_37._m0[36u]);
            uvec4 _4716 = floatBitsToUint(_37._m0[37u]);
            uvec4 _4732 = floatBitsToUint(_37._m0[38u]);
            uvec4 _4748 = floatBitsToUint(_37._m0[39u]);
            uvec4 _4764 = floatBitsToUint(_37._m0[40u]);
            uvec4 _4780 = floatBitsToUint(_37._m0[41u]);
            uvec4 _4796 = floatBitsToUint(_37._m0[42u]);
            uvec4 _4812 = floatBitsToUint(_37._m0[43u]);
            uvec4 _4828 = floatBitsToUint(_37._m0[44u]);
            uvec4 _4844 = floatBitsToUint(_37._m0[45u]);
            uvec4 _4860 = floatBitsToUint(_37._m0[46u]);
            uvec4 _4876 = floatBitsToUint(_37._m0[47u]);
            uvec4 _4892 = floatBitsToUint(_37._m0[48u]);
            uvec4 _4908 = floatBitsToUint(_37._m0[49u]);
            uvec4 _4924 = floatBitsToUint(_37._m0[50u]);
            uvec4 _4940 = floatBitsToUint(_37._m0[51u]);
            uvec4 _4956 = floatBitsToUint(_37._m0[52u]);
            uint _4962 = (((((((((((((0u + spvSDot_uint_uint_uint(_4030, _4141.x, 0)) + spvSDot_uint_uint_uint(_4036, _4201.x, 0)) + spvSDot_uint_uint_uint(_4042, _4261.x, 0)) + spvSDot_uint_uint_uint(_4048, _4321.x, 0)) + spvSDot_uint_uint_uint(_4054, _4383.x, 0)) + spvSDot_uint_uint_uint(_4060, _4447.x, 0)) + spvSDot_uint_uint_uint(_4066, _4510.x, 0)) + spvSDot_uint_uint_uint(_4072, _4574.x, 0)) + spvSDot_uint_uint_uint(_4078, _4636.x, 0)) + spvSDot_uint_uint_uint(_4084, _4700.x, 0)) + spvSDot_uint_uint_uint(_4090, _4764.x, 0)) + spvSDot_uint_uint_uint(_4096, _4828.x, 0)) + spvSDot_uint_uint_uint(_4102, _4892.x, 0)) + spvSDot_uint_uint_uint(_4108, _4956.x, 0);
            uint _4964 = (((((((((((((0u + spvSDot_uint_uint_uint(_4030, _4141.y, 0)) + spvSDot_uint_uint_uint(_4036, _4201.y, 0)) + spvSDot_uint_uint_uint(_4042, _4261.y, 0)) + spvSDot_uint_uint_uint(_4048, _4321.y, 0)) + spvSDot_uint_uint_uint(_4054, _4383.y, 0)) + spvSDot_uint_uint_uint(_4060, _4447.y, 0)) + spvSDot_uint_uint_uint(_4066, _4510.y, 0)) + spvSDot_uint_uint_uint(_4072, _4574.y, 0)) + spvSDot_uint_uint_uint(_4078, _4636.y, 0)) + spvSDot_uint_uint_uint(_4084, _4700.y, 0)) + spvSDot_uint_uint_uint(_4090, _4764.y, 0)) + spvSDot_uint_uint_uint(_4096, _4828.y, 0)) + spvSDot_uint_uint_uint(_4102, _4892.y, 0)) + spvSDot_uint_uint_uint(_4108, _4956.y, 0);
            uint _4966 = (((((((((((((0u + spvSDot_uint_uint_uint(_4030, _4141.z, 0)) + spvSDot_uint_uint_uint(_4036, _4201.z, 0)) + spvSDot_uint_uint_uint(_4042, _4261.z, 0)) + spvSDot_uint_uint_uint(_4048, _4321.z, 0)) + spvSDot_uint_uint_uint(_4054, _4383.z, 0)) + spvSDot_uint_uint_uint(_4060, _4447.z, 0)) + spvSDot_uint_uint_uint(_4066, _4510.z, 0)) + spvSDot_uint_uint_uint(_4072, _4574.z, 0)) + spvSDot_uint_uint_uint(_4078, _4636.z, 0)) + spvSDot_uint_uint_uint(_4084, _4700.z, 0)) + spvSDot_uint_uint_uint(_4090, _4764.z, 0)) + spvSDot_uint_uint_uint(_4096, _4828.z, 0)) + spvSDot_uint_uint_uint(_4102, _4892.z, 0)) + spvSDot_uint_uint_uint(_4108, _4956.z, 0);
            uint _4968 = (((((((((((((0u + spvSDot_uint_uint_uint(_4030, _4141.w, 0)) + spvSDot_uint_uint_uint(_4036, _4201.w, 0)) + spvSDot_uint_uint_uint(_4042, _4261.w, 0)) + spvSDot_uint_uint_uint(_4048, _4321.w, 0)) + spvSDot_uint_uint_uint(_4054, _4383.w, 0)) + spvSDot_uint_uint_uint(_4060, _4447.w, 0)) + spvSDot_uint_uint_uint(_4066, _4510.w, 0)) + spvSDot_uint_uint_uint(_4072, _4574.w, 0)) + spvSDot_uint_uint_uint(_4078, _4636.w, 0)) + spvSDot_uint_uint_uint(_4084, _4700.w, 0)) + spvSDot_uint_uint_uint(_4090, _4764.w, 0)) + spvSDot_uint_uint_uint(_4096, _4828.w, 0)) + spvSDot_uint_uint_uint(_4102, _4892.w, 0)) + spvSDot_uint_uint_uint(_4108, _4956.w, 0);
            uvec4 _4972 = floatBitsToUint(_37._m0[53u]);
            uint _4978 = (((((((((((((0u + spvSDot_uint_uint_uint(_4030, _4156.x, 0)) + spvSDot_uint_uint_uint(_4036, _4216.x, 0)) + spvSDot_uint_uint_uint(_4042, _4276.x, 0)) + spvSDot_uint_uint_uint(_4048, _4336.x, 0)) + spvSDot_uint_uint_uint(_4054, _4399.x, 0)) + spvSDot_uint_uint_uint(_4060, _4463.x, 0)) + spvSDot_uint_uint_uint(_4066, _4526.x, 0)) + spvSDot_uint_uint_uint(_4072, _4590.x, 0)) + spvSDot_uint_uint_uint(_4078, _4652.x, 0)) + spvSDot_uint_uint_uint(_4084, _4716.x, 0)) + spvSDot_uint_uint_uint(_4090, _4780.x, 0)) + spvSDot_uint_uint_uint(_4096, _4844.x, 0)) + spvSDot_uint_uint_uint(_4102, _4908.x, 0)) + spvSDot_uint_uint_uint(_4108, _4972.x, 0);
            uint _4980 = (((((((((((((0u + spvSDot_uint_uint_uint(_4030, _4156.y, 0)) + spvSDot_uint_uint_uint(_4036, _4216.y, 0)) + spvSDot_uint_uint_uint(_4042, _4276.y, 0)) + spvSDot_uint_uint_uint(_4048, _4336.y, 0)) + spvSDot_uint_uint_uint(_4054, _4399.y, 0)) + spvSDot_uint_uint_uint(_4060, _4463.y, 0)) + spvSDot_uint_uint_uint(_4066, _4526.y, 0)) + spvSDot_uint_uint_uint(_4072, _4590.y, 0)) + spvSDot_uint_uint_uint(_4078, _4652.y, 0)) + spvSDot_uint_uint_uint(_4084, _4716.y, 0)) + spvSDot_uint_uint_uint(_4090, _4780.y, 0)) + spvSDot_uint_uint_uint(_4096, _4844.y, 0)) + spvSDot_uint_uint_uint(_4102, _4908.y, 0)) + spvSDot_uint_uint_uint(_4108, _4972.y, 0);
            uint _4982 = (((((((((((((0u + spvSDot_uint_uint_uint(_4030, _4156.z, 0)) + spvSDot_uint_uint_uint(_4036, _4216.z, 0)) + spvSDot_uint_uint_uint(_4042, _4276.z, 0)) + spvSDot_uint_uint_uint(_4048, _4336.z, 0)) + spvSDot_uint_uint_uint(_4054, _4399.z, 0)) + spvSDot_uint_uint_uint(_4060, _4463.z, 0)) + spvSDot_uint_uint_uint(_4066, _4526.z, 0)) + spvSDot_uint_uint_uint(_4072, _4590.z, 0)) + spvSDot_uint_uint_uint(_4078, _4652.z, 0)) + spvSDot_uint_uint_uint(_4084, _4716.z, 0)) + spvSDot_uint_uint_uint(_4090, _4780.z, 0)) + spvSDot_uint_uint_uint(_4096, _4844.z, 0)) + spvSDot_uint_uint_uint(_4102, _4908.z, 0)) + spvSDot_uint_uint_uint(_4108, _4972.z, 0);
            uint _4984 = (((((((((((((0u + spvSDot_uint_uint_uint(_4030, _4156.w, 0)) + spvSDot_uint_uint_uint(_4036, _4216.w, 0)) + spvSDot_uint_uint_uint(_4042, _4276.w, 0)) + spvSDot_uint_uint_uint(_4048, _4336.w, 0)) + spvSDot_uint_uint_uint(_4054, _4399.w, 0)) + spvSDot_uint_uint_uint(_4060, _4463.w, 0)) + spvSDot_uint_uint_uint(_4066, _4526.w, 0)) + spvSDot_uint_uint_uint(_4072, _4590.w, 0)) + spvSDot_uint_uint_uint(_4078, _4652.w, 0)) + spvSDot_uint_uint_uint(_4084, _4716.w, 0)) + spvSDot_uint_uint_uint(_4090, _4780.w, 0)) + spvSDot_uint_uint_uint(_4096, _4844.w, 0)) + spvSDot_uint_uint_uint(_4102, _4908.w, 0)) + spvSDot_uint_uint_uint(_4108, _4972.w, 0);
            uvec4 _4988 = floatBitsToUint(_37._m0[54u]);
            uint _4994 = (((((((((((((0u + spvSDot_uint_uint_uint(_4030, _4171.x, 0)) + spvSDot_uint_uint_uint(_4036, _4231.x, 0)) + spvSDot_uint_uint_uint(_4042, _4291.x, 0)) + spvSDot_uint_uint_uint(_4048, _4352.x, 0)) + spvSDot_uint_uint_uint(_4054, _4415.x, 0)) + spvSDot_uint_uint_uint(_4060, _4479.x, 0)) + spvSDot_uint_uint_uint(_4066, _4542.x, 0)) + spvSDot_uint_uint_uint(_4072, _4605.x, 0)) + spvSDot_uint_uint_uint(_4078, _4668.x, 0)) + spvSDot_uint_uint_uint(_4084, _4732.x, 0)) + spvSDot_uint_uint_uint(_4090, _4796.x, 0)) + spvSDot_uint_uint_uint(_4096, _4860.x, 0)) + spvSDot_uint_uint_uint(_4102, _4924.x, 0)) + spvSDot_uint_uint_uint(_4108, _4988.x, 0);
            uint _4996 = (((((((((((((0u + spvSDot_uint_uint_uint(_4030, _4171.y, 0)) + spvSDot_uint_uint_uint(_4036, _4231.y, 0)) + spvSDot_uint_uint_uint(_4042, _4291.y, 0)) + spvSDot_uint_uint_uint(_4048, _4352.y, 0)) + spvSDot_uint_uint_uint(_4054, _4415.y, 0)) + spvSDot_uint_uint_uint(_4060, _4479.y, 0)) + spvSDot_uint_uint_uint(_4066, _4542.y, 0)) + spvSDot_uint_uint_uint(_4072, _4605.y, 0)) + spvSDot_uint_uint_uint(_4078, _4668.y, 0)) + spvSDot_uint_uint_uint(_4084, _4732.y, 0)) + spvSDot_uint_uint_uint(_4090, _4796.y, 0)) + spvSDot_uint_uint_uint(_4096, _4860.y, 0)) + spvSDot_uint_uint_uint(_4102, _4924.y, 0)) + spvSDot_uint_uint_uint(_4108, _4988.y, 0);
            uint _4998 = (((((((((((((0u + spvSDot_uint_uint_uint(_4030, _4171.z, 0)) + spvSDot_uint_uint_uint(_4036, _4231.z, 0)) + spvSDot_uint_uint_uint(_4042, _4291.z, 0)) + spvSDot_uint_uint_uint(_4048, _4352.z, 0)) + spvSDot_uint_uint_uint(_4054, _4415.z, 0)) + spvSDot_uint_uint_uint(_4060, _4479.z, 0)) + spvSDot_uint_uint_uint(_4066, _4542.z, 0)) + spvSDot_uint_uint_uint(_4072, _4605.z, 0)) + spvSDot_uint_uint_uint(_4078, _4668.z, 0)) + spvSDot_uint_uint_uint(_4084, _4732.z, 0)) + spvSDot_uint_uint_uint(_4090, _4796.z, 0)) + spvSDot_uint_uint_uint(_4096, _4860.z, 0)) + spvSDot_uint_uint_uint(_4102, _4924.z, 0)) + spvSDot_uint_uint_uint(_4108, _4988.z, 0);
            uint _5000 = (((((((((((((0u + spvSDot_uint_uint_uint(_4030, _4171.w, 0)) + spvSDot_uint_uint_uint(_4036, _4231.w, 0)) + spvSDot_uint_uint_uint(_4042, _4291.w, 0)) + spvSDot_uint_uint_uint(_4048, _4352.w, 0)) + spvSDot_uint_uint_uint(_4054, _4415.w, 0)) + spvSDot_uint_uint_uint(_4060, _4479.w, 0)) + spvSDot_uint_uint_uint(_4066, _4542.w, 0)) + spvSDot_uint_uint_uint(_4072, _4605.w, 0)) + spvSDot_uint_uint_uint(_4078, _4668.w, 0)) + spvSDot_uint_uint_uint(_4084, _4732.w, 0)) + spvSDot_uint_uint_uint(_4090, _4796.w, 0)) + spvSDot_uint_uint_uint(_4096, _4860.w, 0)) + spvSDot_uint_uint_uint(_4102, _4924.w, 0)) + spvSDot_uint_uint_uint(_4108, _4988.w, 0);
            uvec4 _5004 = floatBitsToUint(_37._m0[55u]);
            uint _5010 = (((((((((((((0u + spvSDot_uint_uint_uint(_4030, _4186.x, 0)) + spvSDot_uint_uint_uint(_4036, _4246.x, 0)) + spvSDot_uint_uint_uint(_4042, _4306.x, 0)) + spvSDot_uint_uint_uint(_4048, _4368.x, 0)) + spvSDot_uint_uint_uint(_4054, _4431.x, 0)) + spvSDot_uint_uint_uint(_4060, _4495.x, 0)) + spvSDot_uint_uint_uint(_4066, _4558.x, 0)) + spvSDot_uint_uint_uint(_4072, _4620.x, 0)) + spvSDot_uint_uint_uint(_4078, _4684.x, 0)) + spvSDot_uint_uint_uint(_4084, _4748.x, 0)) + spvSDot_uint_uint_uint(_4090, _4812.x, 0)) + spvSDot_uint_uint_uint(_4096, _4876.x, 0)) + spvSDot_uint_uint_uint(_4102, _4940.x, 0)) + spvSDot_uint_uint_uint(_4108, _5004.x, 0);
            uint _5012 = (((((((((((((0u + spvSDot_uint_uint_uint(_4030, _4186.y, 0)) + spvSDot_uint_uint_uint(_4036, _4246.y, 0)) + spvSDot_uint_uint_uint(_4042, _4306.y, 0)) + spvSDot_uint_uint_uint(_4048, _4368.y, 0)) + spvSDot_uint_uint_uint(_4054, _4431.y, 0)) + spvSDot_uint_uint_uint(_4060, _4495.y, 0)) + spvSDot_uint_uint_uint(_4066, _4558.y, 0)) + spvSDot_uint_uint_uint(_4072, _4620.y, 0)) + spvSDot_uint_uint_uint(_4078, _4684.y, 0)) + spvSDot_uint_uint_uint(_4084, _4748.y, 0)) + spvSDot_uint_uint_uint(_4090, _4812.y, 0)) + spvSDot_uint_uint_uint(_4096, _4876.y, 0)) + spvSDot_uint_uint_uint(_4102, _4940.y, 0)) + spvSDot_uint_uint_uint(_4108, _5004.y, 0);
            uint _5014 = (((((((((((((0u + spvSDot_uint_uint_uint(_4030, _4186.z, 0)) + spvSDot_uint_uint_uint(_4036, _4246.z, 0)) + spvSDot_uint_uint_uint(_4042, _4306.z, 0)) + spvSDot_uint_uint_uint(_4048, _4368.z, 0)) + spvSDot_uint_uint_uint(_4054, _4431.z, 0)) + spvSDot_uint_uint_uint(_4060, _4495.z, 0)) + spvSDot_uint_uint_uint(_4066, _4558.z, 0)) + spvSDot_uint_uint_uint(_4072, _4620.z, 0)) + spvSDot_uint_uint_uint(_4078, _4684.z, 0)) + spvSDot_uint_uint_uint(_4084, _4748.z, 0)) + spvSDot_uint_uint_uint(_4090, _4812.z, 0)) + spvSDot_uint_uint_uint(_4096, _4876.z, 0)) + spvSDot_uint_uint_uint(_4102, _4940.z, 0)) + spvSDot_uint_uint_uint(_4108, _5004.z, 0);
            uint _5016 = (((((((((((((0u + spvSDot_uint_uint_uint(_4030, _4186.w, 0)) + spvSDot_uint_uint_uint(_4036, _4246.w, 0)) + spvSDot_uint_uint_uint(_4042, _4306.w, 0)) + spvSDot_uint_uint_uint(_4048, _4368.w, 0)) + spvSDot_uint_uint_uint(_4054, _4431.w, 0)) + spvSDot_uint_uint_uint(_4060, _4495.w, 0)) + spvSDot_uint_uint_uint(_4066, _4558.w, 0)) + spvSDot_uint_uint_uint(_4072, _4620.w, 0)) + spvSDot_uint_uint_uint(_4078, _4684.w, 0)) + spvSDot_uint_uint_uint(_4084, _4748.w, 0)) + spvSDot_uint_uint_uint(_4090, _4812.w, 0)) + spvSDot_uint_uint_uint(_4096, _4876.w, 0)) + spvSDot_uint_uint_uint(_4102, _4940.w, 0)) + spvSDot_uint_uint_uint(_4108, _5004.w, 0);
            uvec4 _5020 = floatBitsToUint(_37._m0[56u]);
            uvec4 _5036 = floatBitsToUint(_37._m0[57u]);
            uvec4 _5052 = floatBitsToUint(_37._m0[58u]);
            uvec4 _5068 = floatBitsToUint(_37._m0[59u]);
            uvec4 _5084 = floatBitsToUint(_37._m0[60u]);
            uvec4 _5100 = floatBitsToUint(_37._m0[61u]);
            uvec4 _5116 = floatBitsToUint(_37._m0[62u]);
            uvec4 _5132 = floatBitsToUint(_37._m0[63u]);
            uvec4 _5148 = floatBitsToUint(_37._m0[64u]);
            uvec4 _5164 = floatBitsToUint(_37._m0[65u]);
            uvec4 _5180 = floatBitsToUint(_37._m0[66u]);
            uvec4 _5196 = floatBitsToUint(_37._m0[67u]);
            uvec4 _5212 = floatBitsToUint(_37._m0[68u]);
            uvec4 _5228 = floatBitsToUint(_37._m0[69u]);
            uvec4 _5244 = floatBitsToUint(_37._m0[70u]);
            uvec4 _5260 = floatBitsToUint(_37._m0[71u]);
            uvec4 _5276 = floatBitsToUint(_37._m0[72u]);
            uvec4 _5292 = floatBitsToUint(_37._m0[73u]);
            uvec4 _5308 = floatBitsToUint(_37._m0[74u]);
            uvec4 _5324 = floatBitsToUint(_37._m0[75u]);
            uvec4 _5340 = floatBitsToUint(_37._m0[76u]);
            uvec4 _5357 = floatBitsToUint(_37._m0[77u]);
            uvec4 _5373 = floatBitsToUint(_37._m0[78u]);
            uvec4 _5389 = floatBitsToUint(_37._m0[79u]);
            uint _5470 = uint(min(int(uint(max(int(uint(int((_42._m0[0u].x * float(int((((((_4962 + spvSDot_uint_uint_uint(_4114, _5020.x, 0)) + spvSDot_uint_uint_uint(_4120, _5084.x, 0)) + spvSDot_uint_uint_uint(_4126, _5148.x, 0)) + spvSDot_uint_uint_uint(_4132, _5212.x, 0)) + spvSDot_uint_uint_uint(_4138, _5276.x, 0)) + spvSDot_uint_uint_uint(2155905152u, _5340.x, 0)))) + _46._m0[0u].x))), int(0u)))), int(127u)));
            uint _5471 = uint(min(int(uint(max(int(uint(int((_42._m0[0u].y * float(int((((((_4964 + spvSDot_uint_uint_uint(_4114, _5020.y, 0)) + spvSDot_uint_uint_uint(_4120, _5084.y, 0)) + spvSDot_uint_uint_uint(_4126, _5148.y, 0)) + spvSDot_uint_uint_uint(_4132, _5212.y, 0)) + spvSDot_uint_uint_uint(_4138, _5276.y, 0)) + spvSDot_uint_uint_uint(2155905152u, _5340.y, 0)))) + _46._m0[0u].y))), int(0u)))), int(127u)));
            uint _5472 = uint(min(int(uint(max(int(uint(int((_42._m0[0u].z * float(int((((((_4966 + spvSDot_uint_uint_uint(_4114, _5020.z, 0)) + spvSDot_uint_uint_uint(_4120, _5084.z, 0)) + spvSDot_uint_uint_uint(_4126, _5148.z, 0)) + spvSDot_uint_uint_uint(_4132, _5212.z, 0)) + spvSDot_uint_uint_uint(_4138, _5276.z, 0)) + spvSDot_uint_uint_uint(2155905152u, _5340.z, 0)))) + _46._m0[0u].z))), int(0u)))), int(127u)));
            uint _5473 = uint(min(int(uint(max(int(uint(int((_42._m0[0u].w * float(int((((((_4968 + spvSDot_uint_uint_uint(_4114, _5020.w, 0)) + spvSDot_uint_uint_uint(_4120, _5084.w, 0)) + spvSDot_uint_uint_uint(_4126, _5148.w, 0)) + spvSDot_uint_uint_uint(_4132, _5212.w, 0)) + spvSDot_uint_uint_uint(_4138, _5276.w, 0)) + spvSDot_uint_uint_uint(2155905152u, _5340.w, 0)))) + _46._m0[0u].w))), int(0u)))), int(127u)));
            uint _5516 = uint(min(int(uint(max(int(uint(int((_42._m0[1u].x * float(int((((((_4978 + spvSDot_uint_uint_uint(_4114, _5036.x, 0)) + spvSDot_uint_uint_uint(_4120, _5100.x, 0)) + spvSDot_uint_uint_uint(_4126, _5164.x, 0)) + spvSDot_uint_uint_uint(_4132, _5228.x, 0)) + spvSDot_uint_uint_uint(_4138, _5292.x, 0)) + spvSDot_uint_uint_uint(2155905152u, _5357.x, 0)))) + _46._m0[1u].x))), int(0u)))), int(127u)));
            uint _5517 = uint(min(int(uint(max(int(uint(int((_42._m0[1u].y * float(int((((((_4980 + spvSDot_uint_uint_uint(_4114, _5036.y, 0)) + spvSDot_uint_uint_uint(_4120, _5100.y, 0)) + spvSDot_uint_uint_uint(_4126, _5164.y, 0)) + spvSDot_uint_uint_uint(_4132, _5228.y, 0)) + spvSDot_uint_uint_uint(_4138, _5292.y, 0)) + spvSDot_uint_uint_uint(2155905152u, _5357.y, 0)))) + _46._m0[1u].y))), int(0u)))), int(127u)));
            uint _5518 = uint(min(int(uint(max(int(uint(int((_42._m0[1u].z * float(int((((((_4982 + spvSDot_uint_uint_uint(_4114, _5036.z, 0)) + spvSDot_uint_uint_uint(_4120, _5100.z, 0)) + spvSDot_uint_uint_uint(_4126, _5164.z, 0)) + spvSDot_uint_uint_uint(_4132, _5228.z, 0)) + spvSDot_uint_uint_uint(_4138, _5292.z, 0)) + spvSDot_uint_uint_uint(2155905152u, _5357.z, 0)))) + _46._m0[1u].z))), int(0u)))), int(127u)));
            uint _5519 = uint(min(int(uint(max(int(uint(int((_42._m0[1u].w * float(int((((((_4984 + spvSDot_uint_uint_uint(_4114, _5036.w, 0)) + spvSDot_uint_uint_uint(_4120, _5100.w, 0)) + spvSDot_uint_uint_uint(_4126, _5164.w, 0)) + spvSDot_uint_uint_uint(_4132, _5228.w, 0)) + spvSDot_uint_uint_uint(_4138, _5292.w, 0)) + spvSDot_uint_uint_uint(2155905152u, _5357.w, 0)))) + _46._m0[1u].w))), int(0u)))), int(127u)));
            uint _5562 = uint(min(int(uint(max(int(uint(int((_42._m0[2u].x * float(int((((((_4994 + spvSDot_uint_uint_uint(_4114, _5052.x, 0)) + spvSDot_uint_uint_uint(_4120, _5116.x, 0)) + spvSDot_uint_uint_uint(_4126, _5180.x, 0)) + spvSDot_uint_uint_uint(_4132, _5244.x, 0)) + spvSDot_uint_uint_uint(_4138, _5308.x, 0)) + spvSDot_uint_uint_uint(2155905152u, _5373.x, 0)))) + _46._m0[2u].x))), int(0u)))), int(127u)));
            uint _5563 = uint(min(int(uint(max(int(uint(int((_42._m0[2u].y * float(int((((((_4996 + spvSDot_uint_uint_uint(_4114, _5052.y, 0)) + spvSDot_uint_uint_uint(_4120, _5116.y, 0)) + spvSDot_uint_uint_uint(_4126, _5180.y, 0)) + spvSDot_uint_uint_uint(_4132, _5244.y, 0)) + spvSDot_uint_uint_uint(_4138, _5308.y, 0)) + spvSDot_uint_uint_uint(2155905152u, _5373.y, 0)))) + _46._m0[2u].y))), int(0u)))), int(127u)));
            uint _5564 = uint(min(int(uint(max(int(uint(int((_42._m0[2u].z * float(int((((((_4998 + spvSDot_uint_uint_uint(_4114, _5052.z, 0)) + spvSDot_uint_uint_uint(_4120, _5116.z, 0)) + spvSDot_uint_uint_uint(_4126, _5180.z, 0)) + spvSDot_uint_uint_uint(_4132, _5244.z, 0)) + spvSDot_uint_uint_uint(_4138, _5308.z, 0)) + spvSDot_uint_uint_uint(2155905152u, _5373.z, 0)))) + _46._m0[2u].z))), int(0u)))), int(127u)));
            uint _5565 = uint(min(int(uint(max(int(uint(int((_42._m0[2u].w * float(int((((((_5000 + spvSDot_uint_uint_uint(_4114, _5052.w, 0)) + spvSDot_uint_uint_uint(_4120, _5116.w, 0)) + spvSDot_uint_uint_uint(_4126, _5180.w, 0)) + spvSDot_uint_uint_uint(_4132, _5244.w, 0)) + spvSDot_uint_uint_uint(_4138, _5308.w, 0)) + spvSDot_uint_uint_uint(2155905152u, _5373.w, 0)))) + _46._m0[2u].w))), int(0u)))), int(127u)));
            uint _5608 = uint(min(int(uint(max(int(uint(int((_42._m0[3u].x * float(int((((((_5010 + spvSDot_uint_uint_uint(_4114, _5068.x, 0)) + spvSDot_uint_uint_uint(_4120, _5132.x, 0)) + spvSDot_uint_uint_uint(_4126, _5196.x, 0)) + spvSDot_uint_uint_uint(_4132, _5260.x, 0)) + spvSDot_uint_uint_uint(_4138, _5324.x, 0)) + spvSDot_uint_uint_uint(2155905152u, _5389.x, 0)))) + _46._m0[3u].x))), int(0u)))), int(127u)));
            uint _5609 = uint(min(int(uint(max(int(uint(int((_42._m0[3u].y * float(int((((((_5012 + spvSDot_uint_uint_uint(_4114, _5068.y, 0)) + spvSDot_uint_uint_uint(_4120, _5132.y, 0)) + spvSDot_uint_uint_uint(_4126, _5196.y, 0)) + spvSDot_uint_uint_uint(_4132, _5260.y, 0)) + spvSDot_uint_uint_uint(_4138, _5324.y, 0)) + spvSDot_uint_uint_uint(2155905152u, _5389.y, 0)))) + _46._m0[3u].y))), int(0u)))), int(127u)));
            uint _5610 = uint(min(int(uint(max(int(uint(int((_42._m0[3u].z * float(int((((((_5014 + spvSDot_uint_uint_uint(_4114, _5068.z, 0)) + spvSDot_uint_uint_uint(_4120, _5132.z, 0)) + spvSDot_uint_uint_uint(_4126, _5196.z, 0)) + spvSDot_uint_uint_uint(_4132, _5260.z, 0)) + spvSDot_uint_uint_uint(_4138, _5324.z, 0)) + spvSDot_uint_uint_uint(2155905152u, _5389.z, 0)))) + _46._m0[3u].z))), int(0u)))), int(127u)));
            uint _5611 = uint(min(int(uint(max(int(uint(int((_42._m0[3u].w * float(int((((((_5016 + spvSDot_uint_uint_uint(_4114, _5068.w, 0)) + spvSDot_uint_uint_uint(_4120, _5132.w, 0)) + spvSDot_uint_uint_uint(_4126, _5196.w, 0)) + spvSDot_uint_uint_uint(_4132, _5260.w, 0)) + spvSDot_uint_uint_uint(_4138, _5324.w, 0)) + spvSDot_uint_uint_uint(2155905152u, _5389.w, 0)))) + _46._m0[3u].w))), int(0u)))), int(127u)));
            imageStore(_20, ivec3(uvec3(gl_GlobalInvocationID.x, gl_GlobalInvocationID.y, 0u)), uvec4((((((_5470 >> 31u) << 7u) | (_5470 & 127u)) | ((((_5471 >> 31u) << 7u) | (_5471 & 127u)) << 8u)) | ((((_5472 >> 31u) << 7u) | (_5472 & 127u)) << 16u)) | ((((_5473 >> 31u) << 7u) | (_5473 & 127u)) << 24u), (((((_5516 >> 31u) << 7u) | (_5516 & 127u)) | ((((_5517 >> 31u) << 7u) | (_5517 & 127u)) << 8u)) | ((((_5518 >> 31u) << 7u) | (_5518 & 127u)) << 16u)) | ((((_5519 >> 31u) << 7u) | (_5519 & 127u)) << 24u), (((((_5562 >> 31u) << 7u) | (_5562 & 127u)) | ((((_5563 >> 31u) << 7u) | (_5563 & 127u)) << 8u)) | ((((_5564 >> 31u) << 7u) | (_5564 & 127u)) << 16u)) | ((((_5565 >> 31u) << 7u) | (_5565 & 127u)) << 24u), (((((_5608 >> 31u) << 7u) | (_5608 & 127u)) | ((((_5609 >> 31u) << 7u) | (_5609 & 127u)) << 8u)) | ((((_5610 >> 31u) << 7u) | (_5610 & 127u)) << 16u)) | ((((_5611 >> 31u) << 7u) | (_5611 & 127u)) << 24u)));
        }
    }
}


