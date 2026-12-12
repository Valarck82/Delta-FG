// Ejecuta en la CPU el shader de DeltaNova01 (traducido) sobre una pareja del banco, en el orden del proveedor.
#include "fg17_debug.cpp"
#include <thread>
#include <type_traits>
std::barrier<>* g_sync=nullptr;
#include <vector>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <string>
template<class T> std::vector<T> rd(const char*fn,size_t n){ std::vector<T> v(n); FILE*f=fopen(fn,"rb"); if(!f){fprintf(stderr,"no %s\n",fn); exit(1);} size_t r=fread(v.data(),sizeof(T),n,f); fclose(f); if(r!=n){fprintf(stderr,"corto %s %zu/%zu\n",fn,r,n); exit(1);} return v; }
template<class T> struct Store { std::vector<T> v; int w=0,h=0; void make(int W,int H){w=W;h=H;v.assign((size_t)W*H,T());}
  void rw(RWTexture2D<T>&t){t.w=w;t.h=h;t.data=v.data();} void ro(Texture2D<T>&t){t.w=w;t.h=h;t.data=v.data();} };
template<class F> void dispatch(F fn,int w,int h){ int gw=(w+7)/8*8, gh=(h+7)/8*8; for(int y=0;y<gh;y++) for(int x=0;x<gw;x++) fn(uint3((uint)x,(uint)y,0u)); }
template<class F> void dispatchL(F fn,int w,int h){ int gw=(w+7)/8*8, gh=(h+7)/8*8; for(int y=0;y<gh;y++) for(int x=0;x<gw;x++) fn(uint3((uint)x,(uint)y,0u),(uint)((y%8)*8+x%8)); }
template<class F> void dispatchX(F fn,int w,int h){ if constexpr (std::is_invocable_v<F,uint3,uint>) dispatchL(fn,w,h); else dispatch(fn,w,h); }
// grupos con memoria compartida: un hilo por posicion del grupo, sincronizados en cada barrera
template<class F> void dispatchG(F fn,int ngx,int ngy,int tx,int ty){
  int n=tx*ty; std::barrier<> sync(n); g_sync=&sync; std::vector<std::thread> th;
  for(int l=0;l<n;l++) th.emplace_back([&,l]{ for(int gy=0;gy<ngy;gy++) for(int gx=0;gx<ngx;gx++){
      uint3 lid((uint)(l%tx),(uint)(l/tx),0u), gid((uint)gx,(uint)gy,0u), id((uint)(gx*tx+l%tx),(uint)(gy*ty+l/tx),0u);
      if constexpr (std::is_invocable_v<F,uint3,uint3,uint3,uint>) fn(id,gid,lid,(uint)l); else fn(id,gid,lid);
      sync.arrive_and_wait(); } });
  for(auto&t:th) t.join(); g_sync=nullptr; }
void pc(uint l,uint it,uint r,uint top){ level=l; iter=it; radius=r; lastLevel=top; }
int main(int argc,char**argv){
  const char*dir=argv[1];
  int W,H,Rw,Rh,Wz,Hz,inv,trf; float t;
  { FILE*f=fopen((std::string(dir)+"/params.txt").c_str(),"r"); if(fscanf(f,"%d %d %d %d %d %d %d %d %f",&W,&H,&Rw,&Rh,&Wz,&Hz,&inv,&trf,&t)!=9) return 1; fclose(f); }
  auto path=[&](const char*n){ static std::string s; s=std::string(dir)+"/"+n; return s.c_str(); };
  Store<float4> P,C; P.make(W,H); C.make(W,H);
  P.v=rd<float4>(path("P.bin"),(size_t)W*H); C.v=rd<float4>(path("C.bin"),(size_t)W*H);
  // con HUD: lo que se ve en PH/CH, las limpias en P/C (como en el juego con imagen sin HUD)
  Store<float4> PH,CH; bool hud=false; { FILE*fh=fopen(path("PH.bin"),"rb"); if(fh){ fclose(fh); hud=true; } }
  if(hud){ PH.make(W,H); CH.make(W,H); PH.v=rd<float4>(path("PH.bin"),(size_t)W*H); CH.v=rd<float4>(path("CH.bin"),(size_t)W*H); }
  Store<float2> MV,MVP; MV.make(Rw,Rh); MVP.make(Rw,Rh); MV.v=rd<float2>(path("MV.bin"),(size_t)Rw*Rh); MVP.v=rd<float2>(path("MVP.bin"),(size_t)Rw*Rh);
  Store<float> ZC,ZP; ZC.make(Wz,Hz); ZP.make(Wz,Hz); ZC.v=rd<float>(path("ZC.bin"),(size_t)Wz*Hz); ZP.v=rd<float>(path("ZP.bin"),(size_t)Wz*Hz);
  // constantes
  size=uint2(W,H); motionToUV=float2(1.f/W,1.f/H); motionExtent=float2(1,1); depthExtent=float2(1,1);
  reset=0; inverted=inv; featOff=(getenv("FG_OFF")?(uint)atoi(getenv("FG_OFF")):0u); transfer=trf; cleanPair=hud?1:0; flags=1; cleanCurr=hud?1:0; if(getenv("NOVA_NOGEO")) flags=0;
  int count=1, phase=1;
  { FILE*f=fopen((std::string(dir)+"/params.txt").c_str(),"r"); float d[9]; for(int k=0;k<9;k++) if(fscanf(f,"%f",&d[k])!=1) return 1;
    int c2,p2; if(fscanf(f,"%d %d",&c2,&p2)==2){count=c2; phase=p2;} fclose(f); }
  options=(phase<<8)|(count<<12);
  linearClamp.mode=1; pointClamp.mode=0;
  int hw=(W+1)/2, hh=(H+1)/2, ew=(W+7)/8, eh=(H+7)/8;
  Store<float4> half[2], lp[2]; for(int s=0;s<2;s++){half[s].make(hw,hh); lp[s].make(hw,hh);}
  int lw[7],lh[7]; { int w=(hw+3)/4, h=(hh+3)/4; for(int l=0;l<7;l++){lw[l]=w;lh[l]=h; w=(w+1)/2; h=(h+1)/2;} }
  Store<float> lum[2][7]; Store<uint> cen[2][7], fA[7], fB[7], hintS, fT, hT, fR[3], fRB[3];
  for(int s=0;s<2;s++) for(int l=0;l<7;l++){ lum[s][l].make(lw[l],lh[l]); cen[s][l].make(lw[l],lh[l]); }
  for(int l=0;l<7;l++){ fA[l].make(lw[l],lh[l]); fB[l].make(lw[l],lh[l]); fA[l].rw(flowA[l]); fB[l].rw(flowB[l]); }
  hintS.make(lw[0],lh[0]); hintS.rw(hint); fT.make(lw[0],lh[0]); fT.rw(flowT); hT.make(lw[0],lh[0]); hT.rw(hintT);
  for(int l=0;l<3;l++){ fR[l].make(lw[l],lh[l]); fRB[l].make(lw[l],lh[l]); fR[l].rw(flowR[l]); fRB[l].rw(flowRB[l]); }
  int zw[8],zh[8]; Store<uint> sZ[8],sV[8],sA[8]; { int w=Rw,h=Rh; for(int l=0;l<8;l++){zw[l]=w;zh[l]=h; sZ[l].make(w,h); sV[l].make(w,h); sA[l].make(w,h); sZ[l].rw(lvZ[l]); sV[l].rw(lvV[l]); sA[l].rw(lvA[l]); w=(w+1)/2; h=(h+1)/2;} }
  Store<uint> sOcc,sSelA,sSelB,sVecH,sEv[4],sTr,sTrC,sTrP,sCol[6],sRec[4]; Store<float4> res;
  sOcc.make(Rw,Rh); sOcc.rw(occ); sSelA.make(Rw,Rh); sSelA.rw(selA); sSelB.make(Rw,Rh); sSelB.rw(selB);
  sVecH.make(hw,hh); sVecH.rw(vecH); for(int k=0;k<4;k++){sEv[k].make(ew,eh); sEv[k].rw(ev[k]);}
  sTr.make(ew,eh); sTr.rw(trT); sTrC.make(ew,eh); sTrC.rw(trCm); sTrP.make(ew,eh); sTrP.rw(trPm);
  for(int k=0;k<6;k++){sCol[k].make(W,H); sCol[k].rw(col[k]);} for(int k=0;k<4;k++){sRec[k].make(W,H); sRec[k].rw(rec[k]);}
  res.make(W,H); res.rw(result);
  Store<uint> db[5]; for(int j=0;j<5;j++){ db[j].make(W,H); db[j].rw(dbg[j]); }
  int qw=(hw+1)/2, qh=(hh+1)/2, nw=(W+31)/32, nh=(H+31)/32;
  Store<uint> sShK,sQa,sQb,sQc,sQd,sShZ,sShF,sN0,sN1,sShL;
  sShK.make(hw,hh); sShK.rw(shK); sQa.make(qw,qh); sQa.rw(shQa); sQb.make(qw,qh); sQb.rw(shQb); sQc.make(qw,qh); sQc.rw(shQc); sQd.make(qw,qh); sQd.rw(shQd);
  sShZ.make(qw,qh); sShZ.rw(shZ); sShF.make(qw,qh); sShF.rw(shF); sN0.make(nw,nh); sN0.rw(shN0); sN1.make(nw,nh); sN1.rw(shN1); sShL.make(16,1); sShL.rw(shL);
  Store<float4> sLC; Store<uint> sLD; sLC.make(W,H); sLC.rw(lppC); sLD.make(W,H); sLD.rw(lppD);
  MV.ro(vectors); MVP.ro(prevVectors); ZC.ro(currDepth); ZP.ro(prevDepth);
  // --- trabajo de cada imagen real (P con hueco 0, luego C con hueco 1)
  auto frameWork=[&](int s, Store<float4>&img, Store<float4>&imgH){
    imgH.ro(currColor); img.ro(currClean);
    half[s].rw(halfW); half[s].ro(halfC); lp[s].rw(lpW); lp[s].ro(lpC);
    for(int l=0;l<7;l++){ lum[s][l].rw(lumC[l]); lum[s][l].ro(lumCs[l]); cen[s][l].rw(cenC[l]); }
    pc(0,0,0,0); dispatchX(halfDown,hw,hh); dispatch(lpBox,hw,hh);
    pc(0,0,0,6); dispatch(lumaLevel0,lw[0],lh[0]);
    for(int l=1;l<7;l++){ pc(l,0,0,6); dispatch(pyrDown,lw[l],lh[l]); }
    for(int l=0;l<7;l++){ pc(l,0,0,6); dispatch(censusPass,lw[l],lh[l]); }
  };
  if(hud){ frameWork(0,P,PH); frameWork(1,C,CH); PH.ro(prevColor); P.ro(prevClean); CH.ro(currColor); C.ro(currClean); }
  else { frameWork(0,P,P); frameWork(1,C,C); P.ro(prevColor); P.ro(prevClean); }
  half[0].ro(halfP); lp[0].ro(lpP);
  for(int l=0;l<7;l++){ lum[0][l].ro(lumPs[l]); cen[0][l].rw(cenP[l]); }
  for(int l=6;l>=0;l--){ int iters=l>=2?2:1; for(int it=0;it<iters;it++){ int r=(l==6&&it==0)?3:1;
      pc(l,it,r,6); dispatch(search,lw[l],lh[l]); pc(l,it,r,6); dispatch(median,lw[l],lh[l]); } }
  pc(0,0,0,0);
  dispatch(clearOcc,Rw,Rh); dispatch(splatOcc,Rw,Rh); dispatch(selU,Rw,Rh); dispatchG(selBlurH,(Rw+63)/64,Rh,64,1); dispatchG(selBlurV,Rw,(Rh+63)/64,1,64);
  if(!getenv("NOVA_NOLPP")){   // Nova15: luz pegada a la pantalla
    dispatch(shClear,1,1); dispatchG(shEvid,(hw+7)/8,(hh+7)/8,8,8);
    dispatch(shClear,1,1); dispatchG(shEvid,(hw+7)/8,(hh+7)/8,8,8);   // FG16: "imagen anterior" = esta (factor L)
    dispatch(shQuad,qw,qh); dispatch(shBlurH,qw,qh); dispatch(shBlurV,qw,qh);
    dispatch(shNear0,nw,nh); dispatch(shNear1,nw,nh); dispatch(shFill,qw,qh);
  }
  if (count>1 && phase*2!=count+1){
    pc(0,0,0,6); dispatch(transport,lw[0],lh[0]);
    for(int l=2;l>=0;l--){ pc(l,0,0,2); dispatch(refine,lw[l],lh[l]); pc(l,0,0,2); dispatch(medianR,lw[l],lh[l]); }
  }
  pc(0,0,0,7); dispatch(clearZ,zw[0],zh[0]); dispatch(splatZ,zw[0],zh[0]); dispatch(splatV,zw[0],zh[0]);
  for(int l=1;l<8;l++){ pc(l,0,0,7); dispatch(pullDown,zw[l],zh[l]); }
  for(int l=6;l>=0;l--){ pc(l,0,0,7); dispatch(pushUp,zw[l],zh[l]); }
  pc(0,0,0,0);
  dispatch(genVec,hw,hh);
  dispatch(evid,ew,eh); dispatchG(aggT,(ew+7)/8,(eh+7)/8,8,8); dispatch(splatT,ew,eh);
  dispatchL(composeA,W,H); dispatchG(composeB,(W+7)/8,(H+7)/8,8,8); if(!getenv("NOVA_NOLPP")) dispatch(shMin,W,H);
  FILE*f=fopen(path("out.bin"),"wb"); fwrite(res.v.data(),sizeof(float4),res.v.size(),f); fclose(f);
  auto original=res.v; for(uint mode=1;mode<=32;mode++){ res.v=original; res.rw(result); pc(mode,0,0,0); dispatch(debugPaint,W,H); char n[32]; snprintf(n,32,"debug%02u.bin",mode); f=fopen(path(n),"wb"); fwrite(res.v.data(),sizeof(float4),res.v.size(),f); fclose(f); }
  // diagnostico: vector de la busqueda y confianza
  f=fopen(path("vecH.bin"),"wb"); fwrite(sVecH.v.data(),4,sVecH.v.size(),f); fclose(f);
  f=fopen(path("trT.bin"),"wb"); fwrite(sTr.v.data(),4,sTr.v.size(),f); fclose(f);
  if(getenv("NOVA_DUMP")){
    for(int k=0;k<6;k++){ char n[32]; snprintf(n,32,"col%d.bin",k); f=fopen(path(n),"wb"); fwrite(sCol[k].v.data(),4,sCol[k].v.size(),f); fclose(f); }
    for(int k=0;k<4;k++){ char n[32]; snprintf(n,32,"rec%d.bin",k); f=fopen(path(n),"wb"); fwrite(sRec[k].v.data(),4,sRec[k].v.size(),f); fclose(f); }
    f=fopen(path("trC.bin"),"wb"); fwrite(sTrC.v.data(),4,sTrC.v.size(),f); fclose(f);
    f=fopen(path("trP.bin"),"wb"); fwrite(sTrP.v.data(),4,sTrP.v.size(),f); fclose(f);
    f=fopen(path("lvZ.bin"),"wb"); fwrite(sZ[0].v.data(),4,sZ[0].v.size(),f); fclose(f);
    for(int k=0;k<4;k++){ char n[32]; snprintf(n,32,"ev%d.bin",k); f=fopen(path(n),"wb"); fwrite(sEv[k].v.data(),4,sEv[k].v.size(),f); fclose(f); }
    f=fopen(path("shK.bin"),"wb"); fwrite(sShK.v.data(),4,sShK.v.size(),f); fclose(f);
    f=fopen(path("shF.bin"),"wb"); fwrite(sShF.v.data(),4,sShF.v.size(),f); fclose(f);
    f=fopen(path("shL.bin"),"wb"); fwrite(sShL.v.data(),4,sShL.v.size(),f); fclose(f);
  }
  return 0;
}
