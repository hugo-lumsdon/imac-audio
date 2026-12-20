// Stereo input to four physical iMac16,2 speaker slots. No Apple code.
#include <ladspa.h>
#include <stdlib.h>
#include <math.h>
typedef struct { double b0,b1,b2,a1,a2,z1,z2; } Biquad;
typedef struct {
    float *ports[6];
    Biquad stages[2][6];
    double gain, recovery;
    unsigned long rate;
} DSP;

static Biquad section(double rate, double hz, double q, int high) {
    double w=6.283185307179586*hz/rate, c=cos(w), a=sin(w)/(2*q);
    double b=(high ? 1+c : 1-c)/(2*(1+a));
    return (Biquad){b,high ? -2*b : 2*b,b,-2*c/(1+a),(1-a)/(1+a),0,0};
}
static double tick(Biquad *b, double x) {
    double y=b->b0*x+b->z1;
    b->z1=b->b1*x-b->a1*y+b->z2;
    b->z2=b->b2*x-b->a2*y;
    return y;
}
static void reset(LADSPA_Handle h) {
    DSP *d=h;
    d->gain=1;
    d->recovery=1-exp(-1.0/(0.120*d->rate));
    for(int s=0;s<2;s++) {
        Biquad *b=d->stages[s];
        b[0]=section(d->rate,111.6,0.86,1);
        b[1]=section(d->rate,112,0.70710678,1);
        // Matched fourth-order Linkwitz-Riley pair, in phase at crossover.
        b[2]=b[3]=section(d->rate,3500,0.70710678,1);
        b[4]=b[5]=section(d->rate,3500,0.70710678,0);
    }
}
static LADSPA_Handle create(const LADSPA_Descriptor *desc, unsigned long rate) {
    (void)desc;
    if(rate<8000) return NULL;
    DSP *d=calloc(1,sizeof *d);
    if(d){d->rate=rate; reset(d);}
    return d;
}
static void connect_port(LADSPA_Handle h,unsigned long i,float *p) {
    if(i<6) ((DSP *)h)->ports[i]=p;
}
static void run(LADSPA_Handle h,unsigned long n) {
    DSP *d=h;
    for(unsigned long i=0;i<n;i++) {
        double slots[4], peak=0;
        for(int s=0;s<2;s++) {
            Biquad *b=d->stages[s];
            double x=d->ports[s][i];
            if(!isfinite(x)) x=0;
            x=tick(b+1,tick(b,x));
            slots[2*s]=tick(b+3,tick(b+2,x));
            slots[2*s+1]=tick(b+5,tick(b+4,x));
        }
        for(int k=0;k<4;k++) if(fabs(slots[k])>peak) peak=fabs(slots[k]);
        // Instant attack, linked sample peak control, exponential recovery.
        d->gain+=(1-d->gain)*d->recovery;
        if(peak*d->gain>0.80) d->gain=0.80/peak;
        for(int k=0;k<4;k++)
            d->ports[k+2][i]=(float)(slots[k]*d->gain*(k%2 ? 0.50 : 0.25));
    }
}
#define IN (LADSPA_PORT_INPUT|LADSPA_PORT_AUDIO)
#define OUT (LADSPA_PORT_OUTPUT|LADSPA_PORT_AUDIO)
static const LADSPA_PortDescriptor ports[]={IN,IN,OUT,OUT,OUT,OUT};
static const char * const names[]={"L","R","LH","LL","RH","RL"};
static const LADSPA_PortRangeHint hints[6]={{0}};
static const LADSPA_Descriptor plugin={
    .UniqueID=1624208,.Label="imac162",.Name="iMac16,2 speaker crossover",
    .Maker="iMac Audio contributors",.Copyright="All rights reserved",
    .PortCount=6,.PortDescriptors=ports,.PortNames=names,.PortRangeHints=hints,
    .instantiate=create,.connect_port=connect_port,.activate=reset,.run=run,.cleanup=free
};
const LADSPA_Descriptor *ladspa_descriptor(unsigned long index) {
    return index ? NULL : &plugin;
}
