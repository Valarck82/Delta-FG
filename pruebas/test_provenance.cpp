#include "fg17_debug.cpp"
#include <cassert>
#include <cstdio>
#include <vector>
std::barrier<>* g_sync=nullptr;
int main() {
    assert(debugDominant(0,0,0,0,0,0)==DBG_GEO);
    assert(debugDominant(0,0,0,DBG_GEO_FLAG,0,0)==DBG_GEOPLT);
    assert(debugDominant(1,0,0,0,0,0)==DBG_RELIT);
    assert(debugDominant(1,0,0,DBG_SST_FLAG,0,0)==DBG_SST);
    assert(debugDominant(1,0,1,0,0,0)==DBG_OPT);
    assert(debugDominant(.5,0,.5,0,0,0)==DBG_MIX);
    assert(debugDominant(0,0,0,1,0,0)==DBG_OPT);
    assert(debugDominant(0,0,0,4,.75,0)==DBG_OPT);
    assert(debugDominant(0,0,0,0,0,.75)==DBG_SIL);
    assert(debugDominant(1,0,1.5,0,0,0)==DBG_MIX);
    size=uint2(5,5);
    uint2 center(2,2); uint3 id(2,2,0);
    std::vector<uint> metas(25), differences(25,asuint(.2f));
    std::vector<float4> candidates(25,float4(0,0,0,-1)), colors(25,float4(.25,.25,.25,1)), context(25,float4(.2,.2,.2,1));
    rec[3].w=5; rec[3].h=5; rec[3].data=metas.data();
    lppD.w=5; lppD.h=5; lppD.data=differences.data();
    lppC.w=5; lppC.h=5; lppC.data=candidates.data();
    result.w=5; result.h=5; result.data=colors.data();
    currColor.w=5; currColor.h=5; currColor.data=context.data();
    candidates[12]=float4(.9,.7,.4,1);
    metas[12]=debugTag(4u|(1u<<DBG_LPP_SHIFT),DBG_GEO);
    shMin(id);
    assert(((metas[12]>>8)&255)==DBG_LPP_DONOR && (metas[12]&7)==4);
    assert(colors[12].x==candidates[12].x);
    metas[12]=debugTag(2u|(2u<<DBG_LPP_SHIFT),DBG_SXD);
    shMin(id);
    assert(((metas[12]>>8)&255)==DBG_LPP_RELIT && (metas[12]&7)==2);
    for(auto& d:differences) d=asuint(.01f);
    metas[12]=debugTag(0u|(2u<<DBG_LPP_SHIFT),DBG_GEO);
    colors[12]=float4(.25,.25,.25,1); shMin(id);
    assert(((metas[12]>>8)&255)==DBG_GEO && colors[12].x==.25f);
    level=1; metas[12]=2u; debugPaint(id); assert(colors[12].x==.25f);
    transfer=1; float3 palette=debugPalette(DBG_LPP_RELIT,center);
    assert(palette.x>.7 && palette.y==0 && palette.z>.6);
    assert(debugWeightPack(1,0,0,0)==255u);
    assert(debugWeights(1,0,1,0,0,0)==(255u<<16));
    assert(debugRGB(float3(1,0,0))==1023u);
    assert(debugReasonColor(6,0,center).y>.8);
    assert(debugPair(true,false).z>.8);
    std::puts("PASS: 10 composition classification cases, LPP selection/relighting and rejection, real/HUD bypass, palette.");
}
