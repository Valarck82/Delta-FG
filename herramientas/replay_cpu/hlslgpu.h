// Bloque 1: mock de HLSL para ejecutar deltanova.hlsl en CPU con semantica de GPU lo mas fiel posible.
// Base: FG17Debug/pruebas/hlslrun.h. Cambios (todos medibles con variables de entorno, ver g_cfg):
//  - grupos con memoria compartida ejecutados como fibras (64 hilos logicos por grupo, barrera real, determinista)
//  - round() = redondeo al par mas cercano (DXIL Round_ne), no std::round (alejado de cero)
//  - f32tof16: RNE (por defecto) o hacia cero (FG_F16=rtz), para medir la sensibilidad a la conversion de la GPU
//  - SampleLevel bilineal: pesos exactos (por defecto) o cuantizados a 2^-bits (FG_BILIN_BITS=8)
//  - log/exp: libm (por defecto) o via log2/exp2 en float como compila DXC (FG_TRANSC=1)
//  - min/max/saturate con NaN como la GPU (minNum/maxNum; saturate(NaN)=0)
#pragma once
#include <cmath>
#include <cstdint>
#include <cstdlib>
#include <cstring>
#include <type_traits>
typedef unsigned uint;
struct Cfg { int f16rtz = 0; int bilinBits = 0; int transc = 0; int pointBits = 0; int bilinTrunc = 0; int bilinKinds = 7; int filtRound = 0; int filtRtz = 0; };
extern int g_splatJ;   // -1 = splatV normal; 0..3 = solo esa instruccion de escritura (orden de carrera por instruccion)
extern Cfg g_cfg;
template<class T,int N> struct vec;
template<class T> struct vec<T,2>{ template<class S,class=typename std::enable_if<std::is_arithmetic<S>::value>::type> vec(S s):x(T(s)),y(T(s)){} T x,y; vec():x(),y(){} vec(T a,T b):x(a),y(b){}
  template<class U> vec(const vec<U,2>&o):x(T(o.x)),y(T(o.y)){}
  vec<T,2> sw_xy() const {return *this;} };
template<class T> struct vec<T,3>{ template<class S,class=typename std::enable_if<std::is_arithmetic<S>::value>::type> vec(S s):x(T(s)),y(T(s)),z(T(s)){} T x,y,z; vec():x(),y(),z(){} vec(T a,T b,T c):x(a),y(b),z(c){}
  template<class U> vec(const vec<U,3>&o):x(T(o.x)),y(T(o.y)),z(T(o.z)){}
  template<class U,class S> vec(const vec<U,2>&o,S s):x(T(o.x)),y(T(o.y)),z(T(s)){}
  vec<T,2> sw_xy() const {return {x,y};} vec<T,3> sw_xyz() const {return *this;} };
template<class T> struct vec<T,4>{ template<class S,class=typename std::enable_if<std::is_arithmetic<S>::value>::type> vec(S s):x(T(s)),y(T(s)),z(T(s)),w(T(s)){} T x,y,z,w; vec():x(),y(),z(),w(){} vec(T a,T b,T c,T d):x(a),y(b),z(c),w(d){}
  template<class U> vec(const vec<U,4>&o):x(T(o.x)),y(T(o.y)),z(T(o.z)),w(T(o.w)){}
  template<class U,class S> vec(const vec<U,3>&o,S s):x(T(o.x)),y(T(o.y)),z(T(o.z)),w(T(s)){}
  vec<T,2> sw_xy() const {return {x,y};} vec<T,2> sw_zw() const {return {z,w};} vec<T,3> sw_xyz() const {return {x,y,z};} };
typedef vec<float,2> float2; typedef vec<float,3> float3; typedef vec<float,4> float4;
typedef vec<int,2> int2; typedef vec<int,3> int3; typedef vec<uint,2> uint2; typedef vec<uint,3> uint3;
typedef vec<bool,2> bool2; typedef vec<bool,3> bool3;
template<class T> struct is_arith : std::is_arithmetic<T> {};
#define VOP(op) \
template<class T,int N> vec<T,N> operator op(const vec<T,N>&a,const vec<T,N>&b){vec<T,N> r=a; T*pr=&r.x; const T*pb=&b.x; for(int i=0;i<N;i++) pr[i]=pr[i] op pb[i]; return r;} \
template<class T,int N,class S,class=typename std::enable_if<is_arith<S>::value>::type> vec<T,N> operator op(const vec<T,N>&a,S s){vec<T,N> r=a; T*pr=&r.x; for(int i=0;i<N;i++) pr[i]=pr[i] op T(s); return r;} \
template<class T,int N,class S,class=typename std::enable_if<is_arith<S>::value>::type> vec<T,N> operator op(S s,const vec<T,N>&a){vec<T,N> r=a; T*pr=&r.x; for(int i=0;i<N;i++) pr[i]=T(s) op pr[i]; return r;} \
template<class T,int N,class S> vec<T,N>& operator op##=(vec<T,N>&a,const S&b){a=a op b; return a;}
VOP(+) VOP(-) VOP(*) VOP(/)
template<class T,int N> vec<T,N> operator-(const vec<T,N>&a){vec<T,N> r=a; T*pr=&r.x; for(int i=0;i<N;i++) pr[i]=-pr[i]; return r;}
#define VCMP(op) \
template<class T,int N> vec<bool,N> operator op(const vec<T,N>&a,const vec<T,N>&b){vec<bool,N> r; bool*pr=&r.x; const T*pa=&a.x; const T*pb=&b.x; for(int i=0;i<N;i++) pr[i]=pa[i] op pb[i]; return r;} \
template<class T,int N,class S,class=typename std::enable_if<is_arith<S>::value>::type> vec<bool,N> operator op(const vec<T,N>&a,S s){vec<bool,N> r; bool*pr=&r.x; const T*pa=&a.x; for(int i=0;i<N;i++) pr[i]=pa[i] op T(s); return r;}
VCMP(<) VCMP(>) VCMP(<=) VCMP(>=) VCMP(==) VCMP(!=)
template<int N> bool all(const vec<bool,N>&v){const bool*p=&v.x; for(int i=0;i<N;i++) if(!p[i]) return false; return true;}
template<int N> bool any(const vec<bool,N>&v){const bool*p=&v.x; for(int i=0;i<N;i++) if(p[i]) return true; return false;}
// ---- matematica escalar configurable (el traductor renombra log/exp/round/floor/sqrt/abs/pow -> hlog/hexp/...)
inline float hlog(float x){ return g_cfg.transc ? std::log2(x) * 0.693147180559945f : std::log(x); }
inline float hexp(float x){ return g_cfg.transc ? std::exp2(x * 1.44269504088896f) : std::exp(x); }
inline float hround(float x){ return std::nearbyint(x); }   // DXIL Round_ne: al par mas cercano
inline float hfloor(float x){ return std::floor(x); }
inline float hsqrt(float x){ return std::sqrt(x); }
inline float habs(float x){ return std::fabs(x); }
inline int habs(int x){ return x < 0 ? -x : x; }
inline float hpow(float a, float b){ return g_cfg.transc ? std::exp2(b * std::log2(a)) : std::pow(a, b); }
#define VFN1(fn) template<class T,int N> vec<T,N> fn(const vec<T,N>&a){vec<T,N> r=a; T*p=&r.x; for(int i=0;i<N;i++) p[i]=fn(p[i]); return r;}
VFN1(hlog) VFN1(hexp) VFN1(hround) VFN1(hfloor) VFN1(hsqrt) VFN1(habs)
// min/max: semantica minNum/maxNum (si un operando es NaN, el otro)
template<class C> inline C mn(C a, C b){ if constexpr (std::is_floating_point<C>::value){ if (a != a) return b; if (b != b) return a; } return a<b?a:b; }
template<class C> inline C mx_(C a, C b){ if constexpr (std::is_floating_point<C>::value){ if (a != a) return b; if (b != b) return a; } return a>b?a:b; }
template<class A,class B,class=typename std::enable_if<is_arith<A>::value&&is_arith<B>::value>::type> auto min(A a,B b){typedef typename std::common_type<A,B>::type C; return mn<C>(C(a),C(b));}
template<class A,class B,class=typename std::enable_if<is_arith<A>::value&&is_arith<B>::value>::type> auto max(A a,B b){typedef typename std::common_type<A,B>::type C; return mx_<C>(C(a),C(b));}
template<class T,int N> vec<T,N> min(const vec<T,N>&a,const vec<T,N>&b){vec<T,N> r=a; T*p=&r.x; const T*q=&b.x; for(int i=0;i<N;i++) p[i]=mn<T>(p[i],q[i]); return r;}
template<class T,int N> vec<T,N> max(const vec<T,N>&a,const vec<T,N>&b){vec<T,N> r=a; T*p=&r.x; const T*q=&b.x; for(int i=0;i<N;i++) p[i]=mx_<T>(p[i],q[i]); return r;}
template<class A,class B,class C,class=typename std::enable_if<is_arith<A>::value>::type> auto clamp(A x,B lo,C hi){typedef typename std::common_type<A,B,C>::type T; return min(max(T(x),T(lo)),T(hi));}
template<class T,int N> vec<T,N> clamp(const vec<T,N>&x,const vec<T,N>&lo,const vec<T,N>&hi){return min(max(x,lo),hi);}
inline float saturate(float x){ if (x != x) return 0.f; return x<0?0:(x>1?1:x);}
inline float smoothstep(float a, float b, float x){ float t = saturate((x - a) / (b - a)); return t * t * (3.f - 2.f * t); }   // FG17Debug4
template<class T,class S,class=typename std::enable_if<is_arith<T>::value>::type> auto lerp(T a,T b,S s){return a+(b-a)*s;}
template<class T,int N,class S,class=typename std::enable_if<is_arith<S>::value>::type> vec<T,N> lerp(const vec<T,N>&a,const vec<T,N>&b,S s){return a+(b-a)*T(s);}
template<class T,int N> T dot(const vec<T,N>&a,const vec<T,N>&b){T s=0; const T*p=&a.x; const T*q=&b.x; for(int i=0;i<N;i++) s+=p[i]*q[i]; return s;}
template<class T,int N> T length(const vec<T,N>&a){return hsqrt(dot(a,a));}
inline uint countbits(uint v){return __builtin_popcount(v);}
inline uint f32tof16(float f){
  if (g_cfg.f16rtz) {   // hacia cero: se trunca la mantisa (sin desbordar a infinito)
    uint u; __builtin_memcpy(&u,&f,4); uint s=(u>>16)&0x8000u; int e=int((u>>23)&255u)-127+15; uint m=u&0x7fffffu;
    if (((u>>23)&255u)==255u) return s|0x7c00u|(m?0x200u:0u);
    if (e>=31) return s|0x7bffu;
    if (e<=0) { if (e<-10) return s; m|=0x800000u; return s|(m>>(14-e)); }
    return s|(uint(e)<<10)|(m>>13);
  }
  _Float16 h=(_Float16)f; unsigned short u; __builtin_memcpy(&u,&h,2); return u; }
inline float f16tof32(uint u){unsigned short s=(unsigned short)(u&0xffff); _Float16 h; __builtin_memcpy(&h,&s,2); return (float)h;}
inline float quant_f16(float f){ return f16tof32(f32tof16(f)); }
inline uint asuint(float f){uint u; __builtin_memcpy(&u,&f,4); return u;}
inline float asfloat(uint u){float f; __builtin_memcpy(&f,&u,4); return f;}
inline void InterlockedMax(uint&d,uint v){if(v>d)d=v;}
inline void InterlockedAdd(uint&d,uint v){d+=v;}
inline void InterlockedAdd(int&d,int v){d=int(uint(d)+uint(v));}
inline int asint(uint u){int i; __builtin_memcpy(&i,&u,4); return i;}
// ---- barrera: la implementa el planificador de fibras (replay.cpp)
void fiber_barrier();
inline void GroupMemoryBarrierWithGroupSync(){ fiber_barrier(); }
struct SamplerState{ int mode=1; };
inline float bq(float a){ int b=g_cfg.bilinBits; if(!b) return a; float s=float(1<<b); return (g_cfg.bilinTrunc ? std::floor(a*s) : std::nearbyint(a*s))/s; }
template<class T> struct Texture2D{ int w=0,h=0; const T* data=nullptr; int kind=0;   // kind: 1 UNORM10, 2 FP16, 4 FP32 (filtrado)
  T Load(const int3&p) const { if(p.x<0||p.y<0||p.x>=w||p.y>=h||!data) return T(); return data[p.y*w+p.x]; }
  T at(int x,int y) const { x=x<0?0:(x>=w?w-1:x); y=y<0?0:(y>=h?h-1:y); return data[y*w+x]; }
  T SampleLevel(const SamplerState&s,const float2&uv,float) const { if(!data) return T();
    if(s.mode==0){ float px=uv.x*w, py=uv.y*h; if(g_cfg.pointBits){ float k=float(1<<g_cfg.pointBits); px=std::nearbyint(px*k)/k; py=std::nearbyint(py*k)/k; }
      return at((int)std::floor(px),(int)std::floor(py)); }
    float fx=uv.x*w-.5f, fy=uv.y*h-.5f; int x0=(int)std::floor(fx), y0=(int)std::floor(fy); bool qq=(g_cfg.bilinKinds & kind)!=0; float ax=qq?bq(fx-x0):fx-x0, ay=qq?bq(fy-y0):fy-y0;
    T a=at(x0,y0), b=at(x0+1,y0), c=at(x0,y0+1), d=at(x0+1,y0+1);
    T r=(a*(1-ax)+b*ax)*(1-ay)+(c*(1-ax)+d*ax)*ay;
    if (g_cfg.filtRound & kind) { float*p=(float*)&r; int n=sizeof(T)/4; int sv=g_cfg.f16rtz; g_cfg.f16rtz=g_cfg.filtRtz; for(int i=0;i<n;i++) p[i]=quant_f16(p[i]); g_cfg.f16rtz=sv; }
    return r; }
  void GetDimensions(uint&ww,uint&hh) const {ww=w;hh=h;} };
template<class T> struct RWTexture2D{ int w=0,h=0; T* data=nullptr; static T dummy;
  T& operator[](const uint2&p){ if((int)p.x<0||(int)p.y<0||(int)p.x>=w||(int)p.y>=h||!data){dummy=T(); return dummy;} return data[p.y*w+p.x]; }
  void GetDimensions(uint&ww,uint&hh) const {ww=w;hh=h;} };
template<class T> T RWTexture2D<T>::dummy;
// FG21: buffers estructurados (propietarios de 64 bits) y atomicos de 64 bits (SM 6.6)
template<class T> struct RWStructuredBuffer{ T* data=nullptr; size_t n=0; static T dummy;
  T& operator[](uint i){ if((size_t)i>=n||!data){dummy=T(); return dummy;} return data[i]; } };
template<class T> T RWStructuredBuffer<T>::dummy;
inline void InterlockedMax(uint64_t&d,uint64_t v){if(v>d)d=v;}
template<class T,int N> vec<T,N> saturate(const vec<T,N>&a){vec<T,N> r=a; T*p=&r.x; for(int i=0;i<N;i++) p[i]=saturate(p[i]); return r;}
template<class T,int N,class S,class=typename std::enable_if<is_arith<S>::value>::type> vec<T,N> hpow(const vec<T,N>&a,S s){vec<T,N> r=a; T*p=&r.x; for(int i=0;i<N;i++) p[i]=hpow(p[i],T(s)); return r;}
template<class T,int N> vec<T,N> hpow(const vec<T,N>&a,const vec<T,N>&b){vec<T,N> r=a; T*p=&r.x; const T*q=&b.x; for(int i=0;i<N;i++) p[i]=hpow(p[i],q[i]); return r;}
template<class T,int N> vec<T,N> select(const vec<bool,N>&c,const vec<T,N>&a,const vec<T,N>&b){vec<T,N> r; T*p=&r.x; const bool*cc=&c.x; const T*pa=&a.x; const T*pb=&b.x; for(int i=0;i<N;i++) p[i]=cc[i]?pa[i]:pb[i]; return r;}
template<class T,int N,class S,class=typename std::enable_if<is_arith<S>::value>::type> vec<T,N> max(const vec<T,N>&a,S s){vec<T,N> r=a; T*p=&r.x; for(int i=0;i<N;i++) p[i]=mx_<T>(p[i],T(s)); return r;}
template<class T,int N,class S,class=typename std::enable_if<is_arith<S>::value>::type> vec<T,N> min(const vec<T,N>&a,S s){vec<T,N> r=a; T*p=&r.x; for(int i=0;i<N;i++) p[i]=mn<T>(p[i],T(s)); return r;}
template<class T,int N,class S,class=typename std::enable_if<is_arith<S>::value>::type> vec<T,N> max(S s,const vec<T,N>&a){return max(a,s);}
template<class T,int N,class A,class B,class=typename std::enable_if<is_arith<A>::value&&is_arith<B>::value>::type> vec<T,N> clamp(const vec<T,N>&x,A lo,B hi){return min(max(x,lo),hi);}
#define VOPM(op) template<class T,class U,int N,class=typename std::enable_if<!std::is_same<T,U>::value>::type> auto operator op(const vec<T,N>&a,const vec<U,N>&b){typedef typename std::common_type<T,U>::type C; return vec<C,N>(a) op vec<C,N>(b);}
VOPM(+) VOPM(-) VOPM(*) VOPM(/)
template<class T,int N,class A,class=typename std::enable_if<is_arith<A>::value>::type> vec<T,N> clamp(const vec<T,N>&x,A lo,const vec<T,N>&hi){return min(max(x,lo),hi);}
