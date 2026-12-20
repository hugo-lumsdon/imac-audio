#include <assert.h>
#include <stdio.h>
#include "imac-dsp.c"
int main(void) {
    const LADSPA_Descriptor *p=ladspa_descriptor(0);
    static float buf[6][96000];
    int rates[]={44100,48000,96000};
    int freq[]={40,112,500,3500,10000};
    for(int r=0;r<3;r++) {
        int fs=rates[r];
        DSP *d=p->instantiate(p,fs);
        assert(d);
        for(int i=0;i<6;i++) p->connect_port(d,i,buf[i]);
        for(int s=0;s<2;s++) for(int f=0;f<5;f++) {
            p->activate(d);
            for(int i=0;i<fs;i++){
                buf[s][i]=0.2*sin(6.283185307179586*freq[f]*i/fs);
                buf[1-s][i]=0;
            }
            p->run(d,fs);
            double hi=0,lo=0;
            for(int i=fs/2;i<fs;i++){
                assert(buf[4-2*s][i]==0 && buf[5-2*s][i]==0);
                hi+=pow(buf[2+2*s][i]/0.05,2);
                lo+=pow(buf[3+2*s][i]/0.1,2);
            }
            hi=10*log10(4*hi/fs);lo=10*log10(4*lo/fs);
            if(!s) printf("%d Hz sample rate, %d Hz signal: high %.2f low %.2f dB\n",fs,freq[f],hi,lo);
            if(f==0) assert(lo < -33);
            if(f==2) assert(fabs(lo)<0.3 && hi < -60);
            if(f==3) assert(fabs(hi+6.02)<0.1 && fabs(lo-hi)<0.01);
            if(f==4) assert(lo < -35 && fabs(hi)<0.2);
        }
        p->activate(d);
        for(int i=0;i<fs;i++) buf[0][i]=buf[1][i]=5*sin(6.283185307179586*500*i/fs);
        p->run(d,fs);
        assert(d->gain<0.2);
        for(int i=0;i<fs;i++){
            assert(fabs(buf[2][i])<=.200001 && fabs(buf[3][i])<=.400001);
            assert(buf[2][i]==buf[4][i] && buf[3][i]==buf[5][i]);
            buf[0][i]=buf[1][i]=0;
        }
        p->run(d,fs);
        assert(d->gain>0.999);
        p->cleanup(d);
    }
}
