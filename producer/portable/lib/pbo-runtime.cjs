const fs=require("node:fs"),assert=require("node:assert/strict"),crypto=require("node:crypto"),{createHash}=crypto;

const compress=require("./native-pack.cjs"),{inflateSync}=require("node:zlib");

const names=require("./animation-names.json"),leases=Array(128),CPRS=0x43707273,marker="~Z362~",blockSize=524288;

const digest=(bytes,algorithm)=>createHash(algorithm).update(bytes).digest();

const sha=b=>createHash('sha256').update(b).digest('hex');

function member(name,data,packed=true) {
  const bytes=Buffer.isBuffer(data)?data:Buffer.from(data);
  const compressed=packed?compress(bytes):bytes;
  return compressed.length<bytes.length?{name,body:compressed,raw:bytes.length,method:0x43707273}:{name,body:bytes,raw:0,method:0};
}

function savePbo(dest,entries,prefix='') {
  assert.equal(new Set(entries.map(e=>e.name.toLowerCase())).size,entries.length);
  const chunks=[];
  if(prefix){const b=Buffer.alloc(21);b.writeUInt32LE(0x56657273,1);chunks.push(b,Buffer.from('prefix\0'+prefix+'\0\0'));}
  for(const e of entries){const h=Buffer.alloc(20);h.writeUInt32LE(e.method,0);h.writeUInt32LE(e.raw,4);h.writeUInt32LE(e.body.length,16);chunks.push(Buffer.from(e.name+'\0'),h);}
  chunks.push(Buffer.alloc(21),...entries.map(e=>e.body));
  const data=Buffer.concat(chunks),hash=createHash('sha1').update(data).digest();
  fs.writeFileSync(dest,Buffer.concat([data,Buffer.alloc(1),hash]));return fs.statSync(dest).size;
}

function slotKeys(n,world,file) {
  return [['','missions\\__cur_sp.'],['M','mpmissions\\__cur_mp.']].map(([mode,base])=>'<Key ID="STR_DRP_'+mode+'SLOT'+n+'"><Original>'+base+world+'\\'+file+'</Original></Key>').join('');
}

function leaseInit(id){
  return 'private _key="'+id+'"+str isMultiplayer;private _known=uiNamespace getVariable ["DR_portableLeases",[]];private _slot=_known find _key;if (_slot<0 && {count _known<'+leases.length+'}) then {_slot=_known pushBack _key;uiNamespace setVariable ["DR_portableLeases",_known];};if (_slot<0) exitWith {diag_log "DREPLAY_REFUSED_STALE_SLOT";hint "All animation slots in this Arma session have been used. Restart Arma to clear them.";};DR_carrierClass="DRCarrierR"+str _slot;\n';
}

function unpack(entry) {
    if (entry.file) return fs.readFileSync(entry.file);
    if (!entry.method) return entry.body;
    const src=entry.body, result=Buffer.allocUnsafe(entry.raw);
    let read=0, pos=0, sum=0;
    while (pos<result.length) {
        assert(read<src.length-4,'Truncated compressed flags');
        const flags=src[read++];
        for(let bit=0;bit<8 && pos<result.length;bit++) {
            if (flags & (1<<bit)) {
                assert(read<src.length-4);
                result[pos++]=src[read++];
            } else {
                assert(read+2<=src.length-4);
                const low=src[read++], high=src[read++], distance=low+((high&240)<<4), length=3+(high&15);
                assert(distance>0 && pos+length<=result.length, 'Invalid compressed match');
                for(let i=0;i<length;i++,pos++) result[pos]=pos<distance ? 32 : result[pos-distance];
            }
        }
    }
    assert.equal(read,src.length-4);
    for (const value of result) sum=(sum+value)>>>0;
    assert.equal(sum,src.readUInt32LE(read),'Member checksum failed: '+entry.name);
    return result;
}

function openPbo(file) {
    const bytes = fs.readFileSync(file);
    const entries = [];
    let p = 0;
    while (true) {
        const end = bytes.indexOf(0,p);
        assert(end>=p && end+21<=bytes.length,'Truncated PBO directory');
        const name = bytes.toString('latin1',p,end);
        const header = bytes.subarray(end+1,end+21);
        p=end+21;
        if (!name) {
            assert(header.equals(Buffer.alloc(20)), 'Unsupported PBO header or addon PBO; use an exported replay mission');
            break;
        }
        const method = header.readUInt32LE(0);
        assert(method===0 || method===CPRS, 'Unsupported PBO packing: '+name);
        entries.push({name, method, size:header.readUInt32LE(16), raw:header.readUInt32LE(4)});
    }
    for (const entry of entries) {
        entry.body=bytes.subarray(p,p+entry.size);
        assert.equal(entry.body.length,entry.size,'Truncated file: '+entry.name);
        p+=entry.size;
    }
    assert(bytes.length===p+21 && bytes[p]===0 && digest(bytes.subarray(0,p),'sha1').equals(bytes.subarray(p+1)), 'Mission PBO checksum failed');
    return entries;
}

function expandPage(raw) {
    if(raw.toString('ascii',0,marker.length)!==marker)return raw;
    return Buffer.concat(raw.subarray(marker.length).toString('ascii').split('\n').map(line=>inflateSync(Buffer.from(line,'base64'),{maxOutputLength:blockSize})));
}

module.exports={member,savePbo,slotKeys,leaseInit,unpack,openPbo,expandPage,sha,names};