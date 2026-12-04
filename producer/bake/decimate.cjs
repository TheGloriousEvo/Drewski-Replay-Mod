'use strict';
// One error bound per rotating joint and one per translation channel. Decode
// engine-format rotations and half-floats before comparison; byte equality is
// insufficient for near-constant motion and for equivalent signed quaternions.
const angleTolerance = 0.55 * Math.PI / 180;
const positionTolerance = 0.003;
const LUT = new Float64Array(65536);
for (let i=0;i<LUT.length;i++) {
  const exp=(i>>10)&31, fraction=i&1023;
  LUT[i]=(i&32768?-1:1)*(exp?2**(exp-15)*(1+fraction/1024):2**-14*fraction/1024);
}
function unpack(raw) {
  const out=new Float64Array(raw.length/2);
  for (let i=0,j=0;i<raw.length;i+=14,j+=7) {
    const x=raw.readInt16LE(i),y=raw.readInt16LE(i+2),z=raw.readInt16LE(i+4),w=raw.readInt16LE(i+6);
    const m=1/Math.sqrt(x*x+y*y+z*z+w*w);
    out[j]=x*m;out[j+1]=y*m;out[j+2]=z*m;out[j+3]=w*m;
    out[j+4]=LUT[raw.readUInt16LE(i+8)];out[j+5]=LUT[raw.readUInt16LE(i+10)];out[j+6]=LUT[raw.readUInt16LE(i+12)];
  }
  return out;
}
const tolerance=2*Math.sin(angleTolerance/4);
// Use quaternion chord distance (including the antipode) to preserve very
// small angular errors without the loss of precision of acos(dot).
function error(a,b,u,target,log) {
  let worst=0;
  for (let j=0;j<a.length;j+=7) {
    const g=1-u;
    const f=(a[j]*b[j]+a[j+1]*b[j+1]+a[j+2]*b[j+2]+a[j+3]*b[j+3])<0?-u:u;
    const x=g*a[j]+f*b[j],y=g*a[j+1]+f*b[j+1],z=g*a[j+2]+f*b[j+2],w=g*a[j+3]+f*b[j+3];
    const sign=x*target[j]+y*target[j+1]+z*target[j+2]+w*target[j+3]<0?-1:1;
    const norm=sign/Math.sqrt(x*x+y*y+z*z+w*w);
    const d=(x*norm-target[j])**2+(y*norm-target[j+1])**2+(z*norm-target[j+2])**2+(w*norm-target[j+3])**2;
    const p=(g*a[j+4]+u*b[j+4]-target[j+4])**2+(g*a[j+5]+u*b[j+5]-target[j+5])**2+(g*a[j+6]+u*b[j+6]-target[j+6])**2;
    worst=Math.max(worst,d/(tolerance*tolerance),p/(positionTolerance*positionTolerance));
    if(log){log.chordSq=Math.max(log.chordSq,d);log.positionSq=Math.max(log.positionSq,p);}
  }
  return worst;
}
function interpolate(a,b,u) {
  const c=new Float64Array(a.length);
  for(let j=0;j<c.length;j+=7) {
    const g=1-u, f=(a[j]*b[j]+a[j+1]*b[j+1]+a[j+2]*b[j+2]+a[j+3]*b[j+3])<0?-u:u;
    let norm=0;
    for(let k=0;k<4;k++){c[j+k]=g*a[j+k]+f*b[j+k];norm+=c[j+k]**2;}
    for(let k=0;k<4;k++)c[j+k]/=Math.sqrt(norm);
    for(let k=4;k<7;k++)c[j+k]=g*a[j+k]+u*b[j+k];
  }
  return c;
}
function simplify(rawFrames, times, verifySubframes=false) {
  const frames=rawFrames.map(unpack),n=frames.length;
  if (n<=2) return {keep:frames.map((_,i)=>i),maxDegrees:0,maxMM:0};
  const kept=new Set([0,n-1]),stack=[[0,n-1]];
  while(stack.length) {
    const [lo,hi]=stack.pop();
    if(hi<=lo+1) continue;
    let split=-1,largest=1;
    const inv=1/(times[hi]-times[lo]);
    for(let i=lo+1;i<hi;i++) {
      const e=error(frames[lo],frames[hi],(times[i]-times[lo])*inv,frames[i]);
      if(e>largest){largest=e;split=i;}
    }
    if(split>=0) {kept.add(split);stack.push([lo,split],[split,hi]);continue;}
    if (verifySubframes && hi>lo+1) {
      // Source keys are extrema candidates, but normalised quaternion
      // interpolation also bends between them. Audit each quarter interval.
      for(let i=lo;i<hi;i++) for(let q=1;q<4;q++){
        const f=q/4,t=times[i]+f*(times[i+1]-times[i]);
        const e=error(frames[lo],frames[hi],(t-times[lo])*inv,interpolate(frames[i],frames[i+1],f));
        if(e>largest) {largest=e;split=Math.max(lo+1,Math.min(hi-1,i+(q>=2?1:0)));}
      }
      if(split>=0){kept.add(split);stack.push([lo,split],[split,hi]);}
    }
  }
  const keep=Array.from(kept).sort((a,b)=>a-b),stats={chordSq:0,positionSq:0};
  for(let k=1;k<keep.length;k++) {
    const lo=keep[k-1],hi=keep[k],inv=1/(times[hi]-times[lo]);
    for(let i=lo+1;i<hi;i++) error(frames[lo],frames[hi],(times[i]-times[lo])*inv,frames[i],stats);
    if(verifySubframes && hi>lo+1) for(let i=lo;i<hi;i++) for(let q=1;q<4;q++) {
      const f=q/4, t=times[i]+f*(times[i+1]-times[i]);
      error(frames[lo],frames[hi],(t-times[lo])*inv,interpolate(frames[i],frames[i+1],f),stats);
    }
  }
  return {keep,maxDegrees:4*Math.asin(Math.min(1,Math.sqrt(stats.chordSq)/2))*180/Math.PI,maxMM:1000*Math.sqrt(stats.positionSq)};
}
module.exports={simplify};

