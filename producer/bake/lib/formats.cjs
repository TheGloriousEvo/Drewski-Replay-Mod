// Local asset readers for the replay animation baker.
// Formats: Bohemia's raP/BMTR/PBO documentation and Linux LZO stream specification.
const fs=require('fs'),assert=require('assert'),crypto=require('crypto');
class Reader {
 constructor(b,p=0){this.b=b;this.p=p;}
 take(n){assert(n>=0&&this.p+n<=this.b.length,'Truncated asset');const v=this.b.subarray(this.p,this.p+n);this.p+=n;return v;}
 u8(){return this.take(1)[0];} u32(){return this.take(4).readUInt32LE();} f32(){return this.take(4).readFloatLE();}
 z(){const e=this.b.indexOf(0,this.p);assert(e>=this.p);return this.take(e-this.p+1).subarray(0,-1).toString();}
 var(){let n=0,s=0,v;do{v=this.u8();n+=(v&127)*2**s;s+=7;assert(s<=35);}while(v&128);return n;}
}
function pbo(file){const b=fs.readFileSync(file),r=new Reader(b),entries=[],props={};for(;;){const name=r.z(),a=Array.from({length:5},()=>r.u32());if(!name){if(a[0]===0x56657273){for(let k;(k=r.z());)props[k]=r.z();continue;}break;}entries.push({name,packing:a[0],size:a[4],original:a[1]});}const files=new Map;for(const e of entries){assert.equal(e.packing,0,'Packed PBO entry unsupported '+e.name);files.set(e.name.toLowerCase().replaceAll('\\','/'),r.take(e.size));}return {files,props};}
function rap(b){assert.equal(b.toString('hex',0,4),'00726150');const cache=new Map;
 const value=(r,t)=>{if(t===0||t===4)return r.z();if(t===1)return r.f32();if(t===2)return r.take(4).readInt32LE();if(t===3)return array(r);throw Error('raP value '+t);};
 const array=r=>Array.from({length:r.var()},()=>value(r,r.u8()));
 function body(offset){if(cache.has(offset))return cache.get(offset);const r=new Reader(b,offset),o={parent:r.z(),values:{},classes:{}};cache.set(offset,o);const n=r.var();for(let i=0;i<n;i++){const t=r.u8();if(t===0){const name=r.z(),pos=r.u32();o.classes[name.toLowerCase()]=body(pos);o.classes[name.toLowerCase()].name=name;}else if(t===1){const vt=r.u8(),name=r.z();o.values[name.toLowerCase()]=value(r,vt);}else if(t===2){const name=r.z();o.values[name.toLowerCase()]=array(r);}else if(t===3||t===4){r.z();}else if(t===5){r.u32();const name=r.z();o.values[name.toLowerCase()]=array(r);}else throw Error('raP entry '+t+' at '+r.p);}return o;}return body(16);
}
function lzo(r,size){const out=Buffer.alloc(size);let p=0,state=0;
 const lit=n=>{assert(p+n<=size);r.take(n).copy(out,p);p+=n;};
 const match=(d,n)=>{assert(d>0&&d<=p&&p+n<=size,'Invalid LZO backreference');for(let i=0;i<n;i++)out[p+i]=out[p+i-d];p+=n;};
 const length=(x,mask)=>{let n=x&mask;if(n)return n;let v;while(!(v=r.u8()))n+=255;return n+mask+v;};
 let op=r.u8();if(op>17){lit(op-17);state=Math.min(4,op-17);op=r.u8();}
 for(;;){if(op<16){if(state===0){lit(length(op,15)+3);state=4;}else{const d=(r.u8()<<2)+(op>>2)+(state<4?1:2049),n=state<4?2:3;state=op&3;match(d,n);lit(state);}}
 else if(op>=64){const n=(op>>5)+1,d=(r.u8()<<3)+((op>>2)&7)+1;state=op&3;match(d,n);lit(state);}
 else{const n=length(op,op>=32?31:7)+2,v=r.take(2).readUInt16LE();const d=op>=32?(v>>2)+1:16384+((op&8)<<11)+(v>>2);state=v&3;if(op<32&&d===16384){assert.equal(n,3);break;}match(d,n);lit(state);}op=r.u8();}
 assert.equal(p,size);return out;
}
function bmtr(b){const r=new Reader(b);assert.equal(r.take(4).toString(),'BMTR');const version=r.u32();assert([3,4,5].includes(version));const flag=r.u8(),motion=r.take(12),n=r.u32(),unused=r.u32(),nb=r.u32();assert.equal(nb,r.u32());const bones=Array.from({length:nb},()=>r.z());let props=[];if(version>=5){r.u32();props=Array.from({length:r.u32()},()=>{const u=r.u32(),name=r.z(),phase=r.f32(),value=r.z();return {u,name,phase,value};});}
 assert.equal(n,r.u32());const block=size=>(version>4?r.u8()>0:size>=1024)?lzo(r,size):Buffer.from(r.take(size));const phases=block(n*4),frames=[];for(let i=0;i<n;i++){assert.equal(r.u32(),nb);frames.push(block(nb*14));}assert.equal(r.p,b.length,'Trailing BMTR bytes');return {version,flag,motion,unused,bones,props,phases,frames};}
const u32=n=>{const b=Buffer.alloc(4);b.writeUInt32LE(n);return b;},f32=n=>{const b=Buffer.alloc(4);b.writeFloatLE(n);return b;},z=s=>Buffer.from(s+'\0');
function writeBmtr(a){return Buffer.concat([Buffer.from('BMTR'),u32(5),Buffer.from([a.flag]),a.motion,u32(a.frames.length),u32(a.unused),u32(a.bones.length),u32(a.bones.length),...a.bones.map(z),u32(0),u32(a.props.length),...a.props.flatMap(p=>[u32(p.u),z(p.name),f32(p.phase),z(p.value)]),u32(a.frames.length),Buffer.from([0]),a.phases,...a.frames.flatMap(f=>[u32(a.bones.length),Buffer.from([0]),f])]);}
function writePbo(files,prefix){const headers=[z(''),u32(0x56657273),u32(0),u32(0),u32(0),u32(0),z('prefix'),z(prefix),z('')],data=[];for(const [name,b]of files){headers.push(z(name),u32(0),u32(0),u32(0),u32(0),u32(b.length));data.push(b);}headers.push(z(''),...Array.from({length:5},()=>u32(0)));const body=Buffer.concat([...headers,...data]);return Buffer.concat([body,Buffer.from([0]),crypto.createHash('sha1').update(body).digest()]);}
module.exports={Reader,pbo,rap,bmtr,writeBmtr,writePbo};
