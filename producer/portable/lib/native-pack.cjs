'use strict';

// Arma PBO Cprs: 1 flag bit per token, then either 1 literal byte or
// 2 bytes for a (distance 1..4095, length 3..18) match.
// A shortest path in bit costs also minimizes size after padding the last flag byte.
function compress(input) {
    const size = input.length;
    const previous = new Int32Array(4096);
    const head = new Int32Array(65536).fill(-1);
    const bestLength = new Uint8Array(size);
    const distance = new Uint16Array(size);
    let sum = 0;
    for (let at = 0; at < size; at++) {
        sum = (sum + input[at]) >>> 0;
        if (at+2 >= size) continue;
        const hash = ((input[at]*251 + input[at+1])*251 + input[at+2]) & 65535;
        const limit = Math.min(18, size-at);
        let best = 2, bestDistance = 0;
        // The ring keeps all possible sources in the game's 4095-byte window.
        // A hash collision can only add comparisons; every emitted match is verified.
        for (let pos=head[hash]; pos>=0 && at-pos<4096; pos=previous[pos&4095]) {
            if (input[pos+best] !== input[at+best]) continue;
            let len = 0;
            while (len<limit && input[pos+len] === input[at+len]) len++;
            if (len>best) {
                best=len;
                bestDistance=at-pos;
                if (best === limit) break;
            }
        }
        if (bestDistance) {
            bestLength[at] = best;
            distance[at] = bestDistance;
        }
        previous[at&4095]=head[hash];
        head[hash]=at;
    }

    // Only the next 18 costs are live. The chosen prefix of the longest
    // available match is always valid at that same distance.
    const costs = new Float64Array(32);
    for (let at=size-1;at>=0;at--) {
        let best=9+costs[(at+1)&31], take=1;
        for (let len=bestLength[at];len>=3;len--) {
            const candidate=17+costs[(at+len)&31];
            if (candidate < best) {best=candidate;take=len;}
        }
        bestLength[at]=take;
        costs[at&31]=best;
    }
    const output=Buffer.allocUnsafe(Math.ceil(costs[0]/8)+4);
    let used=0;
    for(let at=0;at<size;) {
        const flagIndex=used++;
        let flags=0;
        for(let bit=0;bit<8 && at<size;bit++){
            const length=bestLength[at];
            if(length===1) {
                flags|=1<<bit;
                output[used++]=input[at];
            } else {
                const offset=distance[at];
                output[used++]=offset & 255;
                output[used++]=((offset>>4)&240) | (length-3);
            }
            at+=length;
        }
        output[flagIndex]=flags;
    }
    if(used+4!==output.length) throw Error('Cprs parse size mismatch');
    output.writeUInt32LE(sum,used);
    return output;
}

module.exports=compress;
