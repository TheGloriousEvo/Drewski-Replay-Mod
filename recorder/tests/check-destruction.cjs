'use strict';
// node check-destruction.cjs decoded.aar.gz server.rpt hc1.rpt hc2.rpt
const fs=require('node:fs'),z=require('node:zlib'),assert=require('node:assert/strict');
const [archive,...logs]=process.argv.slice(2);
assert.equal(logs.length,3);
const texts=logs.map(p=>fs.readFileSync(p,'utf8').replaceAll('""','"'));
const rows=z.gunzipSync(fs.readFileSync(archive)).toString().trim().split(/\r?\n/).map(s=>JSON.parse(s));
const metrics=Object.fromEntries(JSON.parse(texts[0].match(/LAB_RECEIVE\|([^|]+)/)[1]));
assert.equal(metrics.admittedRows,metrics.committedRows);
assert.match(texts[0],/LAB_DONE/);
assert.match(texts[0],/LAB_PEER_COUNT\|2/);
const ids=new Set(),owners=new Set(),missing=[];
for(const text of texts){
    assert.doesNotMatch(text,/Error in expression|Error position:|Error Undefined variable/);
    const fragments=new Map();
    for(const [,key,index,count,str] of text.matchAll(/DR_EXPECT\|(\d+)\|(\d+)\|(\d+)\|([^\r\n]+)"/g)){
        if(!fragments.has(key))fragments.set(key,new Array(+count).fill(null));
        fragments.get(key)[+index]=str;
    }
    const expected=[...fragments.values()].map(parts=>{
        assert(parts.every(Boolean),'Incomplete audit line');
        return JSON.parse(parts.join(''));
    });
    assert(expected.length,'Missing sender audit');
    const cases=[...text.matchAll(/DR_CASE\|(\d+)\|(\d+)\|true\|true\|\[(\d+),(\d+),(\d+)\]/g)];
    assert.equal(cases.length,4,'All four vehicles must be local, registered and observed');
    for(const [,sender,id,leased,,owner] of cases){
        assert.equal(id,leased);assert.equal(sender,owner);
        owners.add(sender);ids.add(id);
        const death=text.split('DR_DEATH|'+sender+'|'+id+'|')[1];
        assert(death,'Missing local Killed event');
        const time=parseInt(death,10),events=rows.filter(r=>r[2]===+id);
        assert(events.some(r=>r[0]==='killed'),'Missing server destruction event');
        // Compare the first final-state bundle against what was actually sent.
        // Never substitute a nearby periodic sample or require handler clocks to agree.
        const sent=expected.filter(r=>r[2]===+id);
        const final=sent.find(r=>r[0]==='rs'&&r[5]===0&&r[6]===0&&String.fromCodePoint(...r[8]).startsWith('[false,'));
        assert(final,'Missing destroyed appearance at source');
        assert(Math.abs(final[1]-time)<=100,'Independent death callback too far from capture');
        const endpoint=final[1], at=events.filter(r=>r[1]===endpoint);
        const bundle=sent.filter(r=>r[1]===endpoint && (r[0]==='rm'||(r[0]==='rs'&&[0,2].includes(r[5]))));
        const bag=at.map(r=>JSON.stringify(r));
        for(const row of bundle){
            const index=bag.indexOf(JSON.stringify(row));
            assert(index>=0,'Missing or modified '+row[0]+' for '+id+' at '+endpoint);
            bag.splice(index,1);
        }
        const motion=at.some(r=>r[0]==='rm'&&r.length===31&&r[18]===-1&&r[19]===-1);
        const state=kind=>{
            const groups=new Map();
            for(const r of at)if(r[0]==='rs'&&r[3]===+sender&&r[5]===kind){
                if(!groups.has(r[4]))groups.set(r[4],new Array(r[7]).fill(null));
                groups.get(r[4])[r[6]]=String.fromCodePoint(...r[8]);
            }
            return [...groups.values()].some(parts=>parts.every(Boolean)&&(kind===0?parts.join('').startsWith('[false,'):parts.join('').startsWith('[[')));
        };
        if(!motion||!state(0)||!state(2))missing.push({id,time,motion,appearance:state(0),damage:state(2)});
    }
}
assert.equal(ids.size,12);assert.equal(owners.size,3);
console.log(JSON.stringify({vehicles:ids.size,owners:owners.size,metrics,missing}));
assert.deepEqual(missing,[]);
assert.equal(metrics.deliveryRejected||0,0);
assert.equal(metrics.mixedRevision||0,0);
const q=rows.find(r=>r[0]==='quality')[1];
for(const field of ['serverDropped','ownerDropped','sequenceGaps','malformed','sequenceConflicts'])assert.equal(q[field],0,field);
assert(q.complete&&!q.partial);
