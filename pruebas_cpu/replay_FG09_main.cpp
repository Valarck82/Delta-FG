// Continuación del banco CPU compartido. Aquí solo se ejecutan los pases de FG09.
#ifndef DBG_REVEALED
// Permite comparar los shaders anteriores con este mismo banco.
#define DBG_REVEALED 0u
static uint diagnosticView() { return 33u; }
#endif
#ifndef DBG_SCREEN_APPEARANCE
#define DBG_SCREEN_APPEARANCE 0u
#endif
struct FrameIn { std::string hud, clean, mv, depth; };
static uint constants[16];

static void evaluate(const FrameIn &frame, int index, uint mode, bool depthValid, uint phase) {
    const int i = index & 1;
    const bool resetFrame = index == 0;
    const bool geometry = !resetFrame && depthValid;
    decodeColor(frame.hud, sColor[i], W, H);
    decodeColor(frame.clean, sClean[i], W, H);
    decodeMV(frame.mv, sMV[i], Rw, Rh);
    decodeDepth(frame.depth, sZ[i], Zw, Zh);
    size = uint2(W,H);
    motionToUV = float2(asfloat(constants[2]), asfloat(constants[3]));
    motionExtent = float2(asfloat(constants[4]), asfloat(constants[5]));
    depthExtent = float2(asfloat(constants[6]), asfloat(constants[7]));
    reset = uint(resetFrame);
    inverted = constants[9];
    nearOverFar = 0;
    transfer = constants[11];
    cleanCurr = 1;
    cleanPair = uint(!resetFrame);
    flags = uint(geometry) | mode;
    options = phase == 0 ? 0x1100 : (0x3000 | (phase << 8));
    linearClamp.mode = 1;
    pointClamp.mode = 0;
    bindAll(i);

    pc(0,0,0,0);
#ifdef FG30_FRAME_VOTE
    prepareFrame(uint3(0,0,0), 0);
#endif
    dispatchFib(halfDown, (hw+7)/8, (hh+7)/8, 8, 8);
    quantF16(sHalf[i]);
    dispatchPlain(lpBox, hw, hh);
    quantF16(sLp[i]);
    pc(0,0,0,6);
    dispatchPlain(lumaLevel0, lw[0], lh[0]);
    for (int l=1; l<7; ++l) {
        pc(l,0,0,6);
        dispatchPlain(pyrDown,lw[l],lh[l]);
    }
    for (int l=0; l<7; ++l) {
        pc(l,0,0,6);
        dispatchPlain(censusPass,lw[l],lh[l]);
    }
    if (!resetFrame) {
        for (int l=6; l>=0; --l) {
            int iterations = l>=2 ? 2 : 1;
            for (int it=0; it<iterations; ++it) {
                pc(l,it,l==6 && it==0 ? 3 : 1,6);
                dispatchPlain(search,lw[l],lh[l]);
                dispatchPlain(median,lw[l],lh[l]);
            }
        }
    }
    if (geometry) {
        pc(0,0,0,0);
        dispatchPlain(selU, Rw, Rh);
        dispatchFib(selBlurH,(Rw+63)/64,Rh,64,1);
        dispatchFib(selBlurV,Rw,(Rh+63)/64,1,64);
    }
    if (!resetFrame && phase != 0 && phase != 2) {
        pc(0,0,0,0);
        dispatchPlain(transport,lw[0],lh[0]);
        for (int l=2; l>=0; --l) {
            pc(l,0,0,2);
            dispatchPlain(refine,lw[l],lh[l]);
            dispatchPlain(medianR,lw[l],lh[l]);
        }
    }
    if (geometry) {
        pc(0,0,0,7);
#ifndef FG30_SHARED_OCC
        dispatchPlain(clearOcc,Rw,Rh);
        dispatchPlain(splatOcc,Rw,Rh);
#endif
        dispatchPlain(clearZ,Rw,Rh);
        dispatchPlain(splatZ,Rw,Rh);
        dispatchPlain(splatV,Rw,Rh);
        for (int l=1; l<8; ++l) {
            pc(l,0,0,7);
            dispatchPlain(pullDown,zw[l],zh[l]);
        }
        for (int l=6; l>=0; --l) {
            pc(l,0,0,7);
            dispatchPlain(pushUp,zw[l],zh[l]);
        }
    }
    pc(0,0,0,0);
    dispatchPlain(genVec,hw,hh);
    if (geometry) {
        dispatchPlain(evid,ew,eh);
        dispatchFib(aggT,(ew+7)/8,(eh+7)/8,8,8);
        dispatchPlain(splatT,ew,eh);
    }
    dispatchFib(composeA,(W+7)/8,(H+7)/8,8,8);
    if (geometry) dispatchFib(composeB,(W+7)/8,(H+7)/8,8,8);
}

static void save(const std::string &folder, int index) {
    std::string suffix = std::to_string(index) + ".raw";
    std::vector<uint32_t> color(sRes.v.size());
    std::vector<unsigned char> mask(sRes.v.size());
    for (size_t k=0; k<sRes.v.size(); ++k) {
        const float4 c=sRes.v[k];
        color[k]=unorm(c.x,1023) | (unorm(c.y,1023)<<10) | (unorm(c.z,1023)<<20) | (unorm(c.w,3)<<30);
        mask[k]=(flags & 5u)==5u && diagnosticView()==33u &&
                ((sRec[3].v[k]&(DBG_REVEALED|DBG_SCREEN_APPEARANCE)) || (!(sRec[3].v[k]&2u) && sCol[1].v[k]==1u));
    }
    FILE *file=fopen((folder+"/out_"+suffix).c_str(),"wb");
    if (!file) std::exit(2);
    fwrite(color.data(),4,color.size(),file);
    fclose(file);
    file=fopen((folder+"/mask_"+suffix).c_str(),"wb");
    if (!file) std::exit(2);
    fwrite(mask.data(),1,mask.size(),file);
    fclose(file);
    if (flags & 4u) {
        // Como en la DLL, el RAW se guarda antes de ejecutar la vista.
        dispatchPlain(paintSilhouetteDebug,W,H);
        const uint gray=unorm(transfer==2u ? .51f : .77f,1023);
        const uint expectedGray=gray | (gray<<10) | (gray<<20) | 0xc0000000u;
        for (size_t k=0; k<sRes.v.size(); ++k) {
            const float4 c=sRes.v[k];
            uint observed=unorm(c.x,1023) | (unorm(c.y,1023)<<10) | (unorm(c.z,1023)<<20) | (unorm(c.w,3)<<30);
            if (diagnosticView()==33u && observed!=(mask[k] ? expectedGray : color[k])) std::exit(3);
            color[k]=observed;
        }
        if (diagnosticView()==33u) return;
        file=fopen((folder+"/debug_"+suffix).c_str(),"wb");
        if (!file) std::exit(2);
        fwrite(color.data(),4,color.size(),file);
        fclose(file);
    }
}

int main(int argc, char **argv) {
    if (argc!=3) return 1;
    FILE *plan=fopen(argv[1],"r");
    if (!plan || fscanf(plan,"%d %d %d %d",&W,&H,&Rw,&Rh)!=4) return 1;
    for (uint &value: constants) if (fscanf(plan,"%x",&value)!=1) return 1;
    int frames;
    if (fscanf(plan,"%d",&frames)!=1) return 1;
    char names[4][1024];
    std::vector<FrameIn> sequence(frames);
    for (auto &frame: sequence) {
        if (fscanf(plan,"%1023s %1023s %1023s %1023s",names[0],names[1],names[2],names[3])!=4) return 1;
        frame={names[0],names[1],names[2],names[3]};
    }
    fclose(plan);
    Zw=Rw;
    Zh=Rh;
    if (Rw==1506 && Rh==847) { Zw=1508; Zh=848; }
    auto number=[](const char *name, int fallback) {
        const char *v=getenv(name);
        return v ? atoi(v) : fallback;
    };
    g_cfg.f16rtz=true;
    g_store16rtz=true;
    g_cfg.bilinBits=8;
    g_cfg.pointBits=8;
    int mode=number("FG09_MODE",6), phase=number("FG09_PHASE",0);
    bool depthValid=number("FG09_DEPTH",1)!=0;
    allocate();
    for (int i=0; i<frames; ++i) {
        evaluate(sequence[i],i,mode,depthValid,phase);
        if (i) save(argv[2],i);
        fprintf(stderr,"FG09, modo %d, fase %d: imagen %d terminada\n",mode,phase,i);
    }
}
