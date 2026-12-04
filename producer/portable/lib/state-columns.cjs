'use strict';
const assert = require('node:assert/strict');
// Keep the old positional run list in-order, replacing only repeated numeric vehicle
// layouts with references into page-local groups. The engine transposes the groups natively.
// Printable base-57 digit planes avoid binary files and string escapes. Arma
// converts each plane with toArray, then combines all digits in one native matrix
// multiplication. Restrict every product, bias and partial sum to exact float32 integers.
function packColumn(numbers) {
    let low=Infinity, high=-Infinity;
    for (const n of numbers) {
        if(!Number.isSafeInteger(n) || Math.abs(n)>16777216) return numbers;
        low=Math.min(low,n);high=Math.max(high,n);
    }
    if(numbers.length<8)return numbers;
    let width=1,power=57;
    while(high-low>=power){width++;power*=57;}
    const bias=low-35*((power-1)/56);
    // Positive digit products sum to n-bias; all alternatives for accumulation,
    // including adding bias first, are within float32's exact integer range.
    if(high-bias>16777216 || Math.abs(bias)>16777216) return numbers;
    const planes=Array(width).fill('');
    for(const value of numbers) {
        let v=value-low;
        for(let i=0;i<width;i++){planes[i]+=String.fromCharCode(35+v%57);v=Math.floor(v/57);}
    }
    const packed=[bias,...planes];
    return JSON.stringify(packed).length < JSON.stringify(numbers).length ? packed : numbers;
}
function unpackColumn(col,count) {
    if(typeof col[1]==='string'){
        const result=Array(count).fill(col[0]);
        for(let i=1;i<col.length;i++) {
            const plane=col[i],weight=57**(i-1);
            for(let j=0;j<count;j++) result[j]+=plane.charCodeAt(j)*weight;
        }
        return result;
    }
    return col.length===1 ? Array(count).fill(col[0]) : col;
}
function encodeRuns(runs) {
    if (!Array.isArray(runs) || !runs.every(run => Array.isArray(run) && run.length === 2)) return null;
    const groups = new Map();
    for (const [first,entries] of runs) {
        if (!Number.isSafeInteger(first) || !Array.isArray(entries)) return null;
        for (const value of entries) {
            if (typeof value === 'number' && value < 0) return null;
            if (!Array.isArray(value) || value[0]!==true || value.length!==3 || !Number.isInteger(value[1])) continue;
            const row=value[2];
            if (!Array.isArray(row) || !row.length || !row.every(Number.isFinite)) continue;
            const key=value[1]+':'+row.length;
            if (!groups.has(key)) groups.set(key,[]);
            groups.get(key).push(value);
        }
    }
    const ids=new Map(), blocks=[];
    for (const values of groups.values()) {
        if (values.length<3) continue;
        // Sort rows by the channels that vary least, clustering vehicle-specific
        // constants before rapidly changing channels; references preserve original order.
        const channelOrder = values[0][2]
            .map((_, index) => [index, new Set(values.map(value => value[2][index])).size])
            .filter(([, distinct]) => distinct > 1)
            .sort((a, b) => a[1] - b[1])
            .map(([index]) => index);
        values.sort((a,b)=>{
            for(const j of channelOrder){const cmp=a[2][j]-b[2][j];if(cmp)return cmp;}
            return 0;
        });
        const width=values[0][2].length, cols=[], seen=new Map();
        for (let col=0;col<width;col++) {
            const numbers=values.map(value=>value[2][col]);
            const key=JSON.stringify(numbers), duplicate=seen.get(key);
            if (duplicate!==undefined) { cols.push(duplicate); continue; }
            seen.set(key,col);
            if (numbers.every(n=>n===numbers[0])) { cols.push([numbers[0]]); continue; }
            cols.push(packColumn(numbers));
        }
        for (const value of values) ids.set(value,-(ids.size+1));
        blocks.push([values[0][1],values.length,cols]);
    }
    if (!blocks.length) return null;
    const compact=runs.map(([first,entries])=>[first,entries.map(v=>ids.get(v)??v)]);
    return [362,blocks,compact];
}
function decodeRuns(compact) {
    const slots=[];
    for(const [layout,count,columns] of compact[1]){
        const vectors=[];
        for(const col of columns) vectors.push(typeof col==='number'?vectors[col] : unpackColumn(col,count));
        for(let row=0;row<count;row++) slots.push([true,layout,vectors.map(col=>col[row])]);
    }
    return compact[2].map(([first,entries])=>[first,entries.map(x=>typeof x==='number'&&x<0?slots[-x-1]:x)]);
}
function candidateStatePage(name,raw) {
    if (!/^replay[\\/]state-blocks[\\/]\d+\.sqf$/i.test(name)) return null;
    let rows;
    const text=raw.toString('utf8').trim();
    try {rows=JSON.parse(text);} catch {return null;}
    // Keep arbitrary game strings and exact numeric lexemes when a future recording
    // uses SQF quoting, escaping, -0, uncommon Unicode or non-canonical number text.
    if (JSON.stringify(rows)!==text || text.includes('\\')) return null;
    const encoded=encodeRuns(rows);
    if(!encoded) return null;
    const bytes=Buffer.from(JSON.stringify(encoded));
    assert.deepEqual(decodeRuns(JSON.parse(bytes)),rows,'State page round trip: '+name);
    return bytes;
}
module.exports={candidateStatePage,decodeRuns};
