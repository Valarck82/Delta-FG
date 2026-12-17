#version 460
#extension GL_EXT_samplerless_texture_functions : require
#extension GL_EXT_spirv_intrinsics : require
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;

layout(set = 0, binding = 0, std140) uniform _32_34
{
    vec4 _m0[5];
} _34;

layout(set = 0, binding = 0) uniform utexture2D _8;
layout(set = 0, binding = 1) uniform texture2D _12;
layout(set = 0, binding = 2) uniform texture2D _13;
layout(set = 0, binding = 3) uniform texture2D _14;
layout(set = 0, binding = 4) uniform texture2D _15;
layout(set = 0, binding = 5) uniform usamplerBuffer _18;
layout(set = 0, binding = 6) uniform usamplerBuffer _19;
layout(set = 0, binding = 7) uniform usamplerBuffer _20;
layout(set = 0, binding = 8) uniform texture2D _21;
layout(set = 0, binding = 9) uniform texture2D _22;
layout(set = 0, binding = 10) uniform texture2D _23;
layout(set = 0, binding = 11) uniform texture2D _24;
layout(set = 0, binding = 12) uniform texture2D _25;
layout(set = 0, binding = 0) uniform writeonly image2D _28;

spirv_instruction(set = "GLSL.std.450", id = 81) float spvNClamp(float, float, float);
spirv_instruction(set = "GLSL.std.450", id = 81) vec2 spvNClamp(vec2, vec2, vec2);
spirv_instruction(set = "GLSL.std.450", id = 81) vec3 spvNClamp(vec3, vec3, vec3);
spirv_instruction(set = "GLSL.std.450", id = 81) vec4 spvNClamp(vec4, vec4, vec4);

void main()
{
    uvec4 _64 = floatBitsToUint(_34._m0[3u]);
    if (!((gl_GlobalInvocationID.x >= _64.x) || (gl_GlobalInvocationID.y >= _64.y)))
    {
        uvec4 _73 = floatBitsToUint(_34._m0[0u]);
        uint _76 = _73.x + gl_GlobalInvocationID.x;
        uint _77 = _73.y + gl_GlobalInvocationID.y;
        uint _80 = _73.z + gl_GlobalInvocationID.x;
        uint _81 = _73.w + gl_GlobalInvocationID.y;
        uvec4 _84 = floatBitsToUint(_34._m0[1u]);
        uint _87 = _84.x + gl_GlobalInvocationID.x;
        uint _88 = _84.y + gl_GlobalInvocationID.y;
        uint _91 = _84.z + gl_GlobalInvocationID.x;
        uint _92 = _84.w + gl_GlobalInvocationID.y;
        uint _93 = gl_GlobalInvocationID.x >> 1u;
        uint _94 = gl_GlobalInvocationID.y >> 1u;
        uvec4 _95 = texelFetch(_8, ivec2(uvec2(_93, _94)), int(0u));
        uint _98 = _95.x;
        uint _99 = _95.y;
        uint _100 = _95.z;
        uint _101 = _95.w;
        uint _106 = ((gl_GlobalInvocationID.y << 1u) & 2u) | (gl_GlobalInvocationID.x & 1u);
        uint _107 = _106 * 4u;
        uvec4 _120 = uvec4(texelFetch(_18, int(_107)).x, texelFetch(_18, int(_107 + 1u)).x, texelFetch(_18, int(_107 + 2u)).x, texelFetch(_18, int(_107 + 3u)).x);
        uint _121 = _120.x;
        uint _122 = _120.y;
        uint _123 = _120.z;
        uint _124 = _120.w;
        uint _191 = (((((((((((((((0u + (uint(bitfieldExtract(int(_98), int(0u), int(8u))) * uint(bitfieldExtract(int(_121), int(0u), int(8u))))) + (uint(bitfieldExtract(int(_98), int(8u), int(8u))) * uint(bitfieldExtract(int(_121), int(8u), int(8u))))) + (uint(bitfieldExtract(int(_98), int(16u), int(8u))) * uint(bitfieldExtract(int(_121), int(16u), int(8u))))) + (uint(bitfieldExtract(int(_98), int(24u), int(8u))) * uint(bitfieldExtract(int(_121), int(24u), int(8u))))) + (uint(bitfieldExtract(int(_99), int(0u), int(8u))) * uint(bitfieldExtract(int(_122), int(0u), int(8u))))) + (uint(bitfieldExtract(int(_99), int(8u), int(8u))) * uint(bitfieldExtract(int(_122), int(8u), int(8u))))) + (uint(bitfieldExtract(int(_99), int(16u), int(8u))) * uint(bitfieldExtract(int(_122), int(16u), int(8u))))) + (uint(bitfieldExtract(int(_99), int(24u), int(8u))) * uint(bitfieldExtract(int(_122), int(24u), int(8u))))) + (uint(bitfieldExtract(int(_100), int(0u), int(8u))) * uint(bitfieldExtract(int(_123), int(0u), int(8u))))) + (uint(bitfieldExtract(int(_100), int(8u), int(8u))) * uint(bitfieldExtract(int(_123), int(8u), int(8u))))) + (uint(bitfieldExtract(int(_100), int(16u), int(8u))) * uint(bitfieldExtract(int(_123), int(16u), int(8u))))) + (uint(bitfieldExtract(int(_100), int(24u), int(8u))) * uint(bitfieldExtract(int(_123), int(24u), int(8u))))) + (uint(bitfieldExtract(int(_101), int(0u), int(8u))) * uint(bitfieldExtract(int(_124), int(0u), int(8u))))) + (uint(bitfieldExtract(int(_101), int(8u), int(8u))) * uint(bitfieldExtract(int(_124), int(8u), int(8u))))) + (uint(bitfieldExtract(int(_101), int(16u), int(8u))) * uint(bitfieldExtract(int(_124), int(16u), int(8u))))) + (uint(bitfieldExtract(int(_101), int(24u), int(8u))) * uint(bitfieldExtract(int(_124), int(24u), int(8u))));
        uint _194 = ((_106 | 4u) * 4u) + 0u;
        uvec4 _206 = uvec4(texelFetch(_18, int(_194)).x, texelFetch(_18, int(_194 + 1u)).x, texelFetch(_18, int(_194 + 2u)).x, texelFetch(_18, int(_194 + 3u)).x);
        uint _207 = _206.x;
        uint _208 = _206.y;
        uint _209 = _206.z;
        uint _210 = _206.w;
        uint _274 = (((((((((((((((0u + (uint(bitfieldExtract(int(_98), int(0u), int(8u))) * uint(bitfieldExtract(int(_207), int(0u), int(8u))))) + (uint(bitfieldExtract(int(_98), int(8u), int(8u))) * uint(bitfieldExtract(int(_207), int(8u), int(8u))))) + (uint(bitfieldExtract(int(_98), int(16u), int(8u))) * uint(bitfieldExtract(int(_207), int(16u), int(8u))))) + (uint(bitfieldExtract(int(_98), int(24u), int(8u))) * uint(bitfieldExtract(int(_207), int(24u), int(8u))))) + (uint(bitfieldExtract(int(_99), int(0u), int(8u))) * uint(bitfieldExtract(int(_208), int(0u), int(8u))))) + (uint(bitfieldExtract(int(_99), int(8u), int(8u))) * uint(bitfieldExtract(int(_208), int(8u), int(8u))))) + (uint(bitfieldExtract(int(_99), int(16u), int(8u))) * uint(bitfieldExtract(int(_208), int(16u), int(8u))))) + (uint(bitfieldExtract(int(_99), int(24u), int(8u))) * uint(bitfieldExtract(int(_208), int(24u), int(8u))))) + (uint(bitfieldExtract(int(_100), int(0u), int(8u))) * uint(bitfieldExtract(int(_209), int(0u), int(8u))))) + (uint(bitfieldExtract(int(_100), int(8u), int(8u))) * uint(bitfieldExtract(int(_209), int(8u), int(8u))))) + (uint(bitfieldExtract(int(_100), int(16u), int(8u))) * uint(bitfieldExtract(int(_209), int(16u), int(8u))))) + (uint(bitfieldExtract(int(_100), int(24u), int(8u))) * uint(bitfieldExtract(int(_209), int(24u), int(8u))))) + (uint(bitfieldExtract(int(_101), int(0u), int(8u))) * uint(bitfieldExtract(int(_210), int(0u), int(8u))))) + (uint(bitfieldExtract(int(_101), int(8u), int(8u))) * uint(bitfieldExtract(int(_210), int(8u), int(8u))))) + (uint(bitfieldExtract(int(_101), int(16u), int(8u))) * uint(bitfieldExtract(int(_210), int(16u), int(8u))))) + (uint(bitfieldExtract(int(_101), int(24u), int(8u))) * uint(bitfieldExtract(int(_210), int(24u), int(8u))));
        uint _277 = ((_106 | 8u) * 4u) + 0u;
        uvec4 _289 = uvec4(texelFetch(_18, int(_277)).x, texelFetch(_18, int(_277 + 1u)).x, texelFetch(_18, int(_277 + 2u)).x, texelFetch(_18, int(_277 + 3u)).x);
        uint _290 = _289.x;
        uint _291 = _289.y;
        uint _292 = _289.z;
        uint _293 = _289.w;
        uint _357 = (((((((((((((((0u + (uint(bitfieldExtract(int(_98), int(0u), int(8u))) * uint(bitfieldExtract(int(_290), int(0u), int(8u))))) + (uint(bitfieldExtract(int(_98), int(8u), int(8u))) * uint(bitfieldExtract(int(_290), int(8u), int(8u))))) + (uint(bitfieldExtract(int(_98), int(16u), int(8u))) * uint(bitfieldExtract(int(_290), int(16u), int(8u))))) + (uint(bitfieldExtract(int(_98), int(24u), int(8u))) * uint(bitfieldExtract(int(_290), int(24u), int(8u))))) + (uint(bitfieldExtract(int(_99), int(0u), int(8u))) * uint(bitfieldExtract(int(_291), int(0u), int(8u))))) + (uint(bitfieldExtract(int(_99), int(8u), int(8u))) * uint(bitfieldExtract(int(_291), int(8u), int(8u))))) + (uint(bitfieldExtract(int(_99), int(16u), int(8u))) * uint(bitfieldExtract(int(_291), int(16u), int(8u))))) + (uint(bitfieldExtract(int(_99), int(24u), int(8u))) * uint(bitfieldExtract(int(_291), int(24u), int(8u))))) + (uint(bitfieldExtract(int(_100), int(0u), int(8u))) * uint(bitfieldExtract(int(_292), int(0u), int(8u))))) + (uint(bitfieldExtract(int(_100), int(8u), int(8u))) * uint(bitfieldExtract(int(_292), int(8u), int(8u))))) + (uint(bitfieldExtract(int(_100), int(16u), int(8u))) * uint(bitfieldExtract(int(_292), int(16u), int(8u))))) + (uint(bitfieldExtract(int(_100), int(24u), int(8u))) * uint(bitfieldExtract(int(_292), int(24u), int(8u))))) + (uint(bitfieldExtract(int(_101), int(0u), int(8u))) * uint(bitfieldExtract(int(_293), int(0u), int(8u))))) + (uint(bitfieldExtract(int(_101), int(8u), int(8u))) * uint(bitfieldExtract(int(_293), int(8u), int(8u))))) + (uint(bitfieldExtract(int(_101), int(16u), int(8u))) * uint(bitfieldExtract(int(_293), int(16u), int(8u))))) + (uint(bitfieldExtract(int(_101), int(24u), int(8u))) * uint(bitfieldExtract(int(_293), int(24u), int(8u))));
        uint _361 = ((_106 | 12u) * 4u) + 0u;
        uvec4 _373 = uvec4(texelFetch(_18, int(_361)).x, texelFetch(_18, int(_361 + 1u)).x, texelFetch(_18, int(_361 + 2u)).x, texelFetch(_18, int(_361 + 3u)).x);
        uint _374 = _373.x;
        uint _375 = _373.y;
        uint _376 = _373.z;
        uint _377 = _373.w;
        uint _441 = (((((((((((((((0u + (uint(bitfieldExtract(int(_98), int(0u), int(8u))) * uint(bitfieldExtract(int(_374), int(0u), int(8u))))) + (uint(bitfieldExtract(int(_98), int(8u), int(8u))) * uint(bitfieldExtract(int(_374), int(8u), int(8u))))) + (uint(bitfieldExtract(int(_98), int(16u), int(8u))) * uint(bitfieldExtract(int(_374), int(16u), int(8u))))) + (uint(bitfieldExtract(int(_98), int(24u), int(8u))) * uint(bitfieldExtract(int(_374), int(24u), int(8u))))) + (uint(bitfieldExtract(int(_99), int(0u), int(8u))) * uint(bitfieldExtract(int(_375), int(0u), int(8u))))) + (uint(bitfieldExtract(int(_99), int(8u), int(8u))) * uint(bitfieldExtract(int(_375), int(8u), int(8u))))) + (uint(bitfieldExtract(int(_99), int(16u), int(8u))) * uint(bitfieldExtract(int(_375), int(16u), int(8u))))) + (uint(bitfieldExtract(int(_99), int(24u), int(8u))) * uint(bitfieldExtract(int(_375), int(24u), int(8u))))) + (uint(bitfieldExtract(int(_100), int(0u), int(8u))) * uint(bitfieldExtract(int(_376), int(0u), int(8u))))) + (uint(bitfieldExtract(int(_100), int(8u), int(8u))) * uint(bitfieldExtract(int(_376), int(8u), int(8u))))) + (uint(bitfieldExtract(int(_100), int(16u), int(8u))) * uint(bitfieldExtract(int(_376), int(16u), int(8u))))) + (uint(bitfieldExtract(int(_100), int(24u), int(8u))) * uint(bitfieldExtract(int(_376), int(24u), int(8u))))) + (uint(bitfieldExtract(int(_101), int(0u), int(8u))) * uint(bitfieldExtract(int(_377), int(0u), int(8u))))) + (uint(bitfieldExtract(int(_101), int(8u), int(8u))) * uint(bitfieldExtract(int(_377), int(8u), int(8u))))) + (uint(bitfieldExtract(int(_101), int(16u), int(8u))) * uint(bitfieldExtract(int(_377), int(16u), int(8u))))) + (uint(bitfieldExtract(int(_101), int(24u), int(8u))) * uint(bitfieldExtract(int(_377), int(24u), int(8u))));
        uint _444 = ((_106 | 16u) * 4u) + 0u;
        uvec4 _456 = uvec4(texelFetch(_18, int(_444)).x, texelFetch(_18, int(_444 + 1u)).x, texelFetch(_18, int(_444 + 2u)).x, texelFetch(_18, int(_444 + 3u)).x);
        uint _457 = _456.x;
        uint _458 = _456.y;
        uint _459 = _456.z;
        uint _460 = _456.w;
        uint _524 = (((((((((((((((0u + (uint(bitfieldExtract(int(_98), int(0u), int(8u))) * uint(bitfieldExtract(int(_457), int(0u), int(8u))))) + (uint(bitfieldExtract(int(_98), int(8u), int(8u))) * uint(bitfieldExtract(int(_457), int(8u), int(8u))))) + (uint(bitfieldExtract(int(_98), int(16u), int(8u))) * uint(bitfieldExtract(int(_457), int(16u), int(8u))))) + (uint(bitfieldExtract(int(_98), int(24u), int(8u))) * uint(bitfieldExtract(int(_457), int(24u), int(8u))))) + (uint(bitfieldExtract(int(_99), int(0u), int(8u))) * uint(bitfieldExtract(int(_458), int(0u), int(8u))))) + (uint(bitfieldExtract(int(_99), int(8u), int(8u))) * uint(bitfieldExtract(int(_458), int(8u), int(8u))))) + (uint(bitfieldExtract(int(_99), int(16u), int(8u))) * uint(bitfieldExtract(int(_458), int(16u), int(8u))))) + (uint(bitfieldExtract(int(_99), int(24u), int(8u))) * uint(bitfieldExtract(int(_458), int(24u), int(8u))))) + (uint(bitfieldExtract(int(_100), int(0u), int(8u))) * uint(bitfieldExtract(int(_459), int(0u), int(8u))))) + (uint(bitfieldExtract(int(_100), int(8u), int(8u))) * uint(bitfieldExtract(int(_459), int(8u), int(8u))))) + (uint(bitfieldExtract(int(_100), int(16u), int(8u))) * uint(bitfieldExtract(int(_459), int(16u), int(8u))))) + (uint(bitfieldExtract(int(_100), int(24u), int(8u))) * uint(bitfieldExtract(int(_459), int(24u), int(8u))))) + (uint(bitfieldExtract(int(_101), int(0u), int(8u))) * uint(bitfieldExtract(int(_460), int(0u), int(8u))))) + (uint(bitfieldExtract(int(_101), int(8u), int(8u))) * uint(bitfieldExtract(int(_460), int(8u), int(8u))))) + (uint(bitfieldExtract(int(_101), int(16u), int(8u))) * uint(bitfieldExtract(int(_460), int(16u), int(8u))))) + (uint(bitfieldExtract(int(_101), int(24u), int(8u))) * uint(bitfieldExtract(int(_460), int(24u), int(8u))));
        float _585 = 1.0 / (exp2((uintBitsToFloat(texelFetch(_20, int(_106)).x) + (uintBitsToFloat(texelFetch(_19, int(_106)).x) * float(int(_191)))) * (-1.44269502162933349609375)) + 1.0);
        float _589 = 1.0 / (exp2((uintBitsToFloat(texelFetch(_20, int(_106 + 4u)).x) + (uintBitsToFloat(texelFetch(_19, int(_106 + 4u)).x) * float(int(_274)))) * (-1.44269502162933349609375)) + 1.0);
        float _593 = 1.0 / (exp2((uintBitsToFloat(texelFetch(_20, int(_106 + 8u)).x) + (uintBitsToFloat(texelFetch(_19, int(_106 + 8u)).x) * float(int(_357)))) * (-1.44269502162933349609375)) + 1.0);
        float _597 = 1.0 / (exp2((uintBitsToFloat(texelFetch(_20, int(_106 + 12u)).x) + (uintBitsToFloat(texelFetch(_19, int(_106 + 12u)).x) * float(int(_441)))) * (-1.44269502162933349609375)) + 1.0);
        float _601 = 1.0 / (exp2((uintBitsToFloat(texelFetch(_20, int(_106 + 16u)).x) + (uintBitsToFloat(texelFetch(_19, int(_106 + 16u)).x) * float(int(_524)))) * (-1.44269502162933349609375)) + 1.0);
        vec4 _602 = texelFetch(_14, ivec2(uvec2(gl_GlobalInvocationID.x, gl_GlobalInvocationID.y)), int(0u));
        vec4 _607 = texelFetch(_15, ivec2(uvec2(gl_GlobalInvocationID.x, gl_GlobalInvocationID.y)), int(0u));
        float _609 = _607.x;
        float _610 = _607.y;
        float _611 = _607.z;
        vec4 _612 = texelFetch(_12, ivec2(uvec2(gl_GlobalInvocationID.x, gl_GlobalInvocationID.y)), int(0u));
        vec4 _617 = texelFetch(_13, ivec2(uvec2(gl_GlobalInvocationID.x, gl_GlobalInvocationID.y)), int(0u));
        float _619 = _617.x;
        float _620 = _617.y;
        float _621 = _617.z;
        vec4 _622 = texelFetch(_24, ivec2(uvec2(_91, _92)), int(0u));
        vec4 _627 = texelFetch(_25, ivec2(uvec2(_91, _92)), int(0u));
        float _629 = _627.x;
        float _630 = _627.y;
        float _631 = _627.z;
        float _647 = ((_612.x - _619) * _593) + _619;
        float _648 = ((_612.y - _620) * _593) + _620;
        float _649 = ((_612.z - _621) * _593) + _621;
        float _665 = ((_622.x - _629) * _597) + _629;
        float _666 = ((_622.y - _630) * _597) + _630;
        float _667 = ((_622.z - _631) * _597) + _631;
        float _674 = ((((((((_602.x - _609) * _585) + _609) - _647) * _589) + _647) - _665) * _601) + _665;
        float _675 = ((((((((_602.y - _610) * _585) + _610) - _648) * _589) + _648) - _666) * _601) + _666;
        float _676 = ((((((((_602.z - _611) * _585) + _611) - _649) * _589) + _649) - _667) * _601) + _667;
        uvec4 _679 = floatBitsToUint(_34._m0[3u]);
        uint _680 = _679.z;
        float _818;
        float _819;
        float _820;
        if (_680 == 2u)
        {
            vec4 _794 = texelFetch(_23, ivec2(uvec2(_76, _77)), int(0u));
            float _804 = spvNClamp(texelFetch(_22, ivec2(uvec2(_80, _81)), int(0u)).w * 10.0, 0.0, 1.0);
            float _808 = (_804 * _804) * (3.0 - (_804 * 2.0));
            _818 = (_808 * (_794.x - _674)) + _674;
            _819 = (_808 * (_794.y - _675)) + _675;
            _820 = (_808 * (_794.z - _676)) + _676;
        }
        else
        {
            float _893;
            float _896;
            float _899;
            if (_680 == 3u)
            {
                vec4 _781 = texelFetch(_22, ivec2(uvec2(_80, _81)), int(0u));
                float _787 = 1.0 - _781.w;
                _893 = (_787 * _674) + _781.x;
                _896 = (_787 * _675) + _781.y;
                _899 = (_787 * _676) + _781.z;
            }
            else
            {
                float _892;
                float _895;
                float _898;
                if (_680 == 4u)
                {
                    vec4 _746 = texelFetch(_21, ivec2(uvec2(_87, _88)), int(0u));
                    float _748 = _746.x;
                    float _749 = _746.y;
                    float _750 = _746.z;
                    vec4 _751 = texelFetch(_23, ivec2(uvec2(_76, _77)), int(0u));
                    float _753 = _751.x;
                    float _754 = _751.y;
                    float _755 = _751.z;
                    float _756 = _748 - _753;
                    float _757 = _749 - _754;
                    float _758 = _750 - _755;
                    float _766 = spvNClamp(sqrt(((_756 * _756) + (_757 * _757)) + (_758 * _758)) * 20.0, 0.0, 1.0);
                    float _771 = 1.0 - ((_766 * _766) * (3.0 - (_766 * 2.0)));
                    _892 = (_771 * (_674 - _748)) + _753;
                    _895 = (_771 * (_675 - _749)) + _754;
                    _898 = (_771 * (_676 - _750)) + _755;
                }
                else
                {
                    float _891;
                    float _894;
                    float _897;
                    if (_680 == 5u)
                    {
                        vec4 _685 = texelFetch(_21, ivec2(uvec2(_87, _88)), int(0u));
                        vec4 _690 = texelFetch(_23, ivec2(uvec2(_76, _77)), int(0u));
                        float _692 = _690.x;
                        float _693 = _690.y;
                        float _694 = _690.z;
                        vec4 _695 = texelFetch(_22, ivec2(uvec2(_80, _81)), int(0u));
                        float _697 = _695.x;
                        float _698 = _695.y;
                        float _699 = _695.z;
                        float _701 = 1.0 - _695.w;
                        float _705 = (_701 * _685.x) + _697;
                        float _706 = (_701 * _685.y) + _698;
                        float _707 = (_701 * _685.z) + _699;
                        float _708 = _705 - _692;
                        float _709 = _706 - _693;
                        float _710 = _707 - _694;
                        float _720 = spvNClamp(sqrt(((_708 * _708) + (_709 * _709)) + (_710 * _710)) * 20.0, 0.0, 1.0);
                        float _727 = 1.0 - ((_720 * _720) * (3.0 - (_720 * 2.0)));
                        _891 = (_692 - (_727 * _705)) + (_727 * ((_701 * _674) + _697));
                        _894 = (_693 - (_727 * _706)) + (_727 * ((_701 * _675) + _698));
                        _897 = (_694 - (_727 * _707)) + (_727 * ((_701 * _676) + _699));
                    }
                    else
                    {
                        _891 = _674;
                        _894 = _675;
                        _897 = _676;
                    }
                    _892 = _891;
                    _895 = _894;
                    _898 = _897;
                }
                _893 = _892;
                _896 = _895;
                _899 = _898;
            }
            _818 = _893;
            _819 = _896;
            _820 = _899;
        }
        float _872;
        float _873;
        float _874;
        if (_679.w == 0u)
        {
            _872 = _818;
            _873 = _819;
            _874 = _820;
        }
        else
        {
            uvec4 _825 = floatBitsToUint(_34._m0[2u]);
            uint _829 = (_825.z + 7u) & 4294967288u;
            uint _839 = floatBitsToUint(_34._m0[4u]).x << 4u;
            uint _843 = _93 + 32u;
            bool _845 = _843 >= _829;
            bool _851 = (_94 + 32u) >= ((_825.w + 1u) & 4294967294u);
            bool _868 = (((_843 + _839) >= _829) && (((_93 + 24u) + _839) < _829)) || (((_93 >= (_839 + 24u)) && (_93 < (_839 + 32u))) || ((_845 && _851) || ((((gl_GlobalInvocationID.y | gl_GlobalInvocationID.x) < 64u) || ((gl_GlobalInvocationID.y < 64u) && _845)) || ((gl_GlobalInvocationID.x < 64u) && _851))));
            _872 = _868 ? 1.0 : _818;
            _873 = _868 ? 0.0 : _819;
            _874 = _868 ? 1.0 : _820;
        }
        uvec4 _877 = floatBitsToUint(_34._m0[2u]);
        imageStore(_28, ivec2(uvec2(_877.x + gl_GlobalInvocationID.x, _877.y + gl_GlobalInvocationID.y)), vec4(_872, _873, _874, 1.0));
    }
}


