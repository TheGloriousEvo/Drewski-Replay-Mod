'use strict';

// Applies only to RecorderProbe.VR. IDs 1 and 2 identify its shooter and vehicle.
// Choose a sample inside each actual state window so AI timing may vary by run.
const fs = require('node:fs');
const path = require('node:path');
const pbo = require('../../producer/portable/lib/pbo-runtime.cjs');
const { decodeNativePage } = require('../../producer/portable/lib/native-carrier.cjs');
const { parseData } = require('../../producer/bake/lib/sqf-data.cjs');

const [input, destination] = process.argv.slice(2);
if (!input || !destination || fs.existsSync(destination)) {
    throw Error('Supply the converted VR fixture PBO and a fresh output .VR.pbo path.');
}
const entries = pbo.openPbo(input);
const directory = new Map(entries.map(entry => [entry.name, entry]));
function read(name) {
    const bytes = pbo.unpack(directory.get(name));
    const expanded = bytes.equals(Buffer.from('/*DR366*/[]'))
        ? decodeNativePage(pbo.unpack(directory.get(name + 'c')))
        : pbo.expandPage(bytes);
    return parseData(expanded.toString());
}

const manifest = read('replay\\manifest.sqf');
const spans = [];
for (let chunkIndex = 0; chunkIndex < manifest[5]; chunkIndex++) {
    const pool = read('replay\\state-blocks\\pool' + Math.floor(chunkIndex / 16) + '.sqf');
    const chunk = read('replay\\chunks\\' + chunkIndex + '.sqf');
    const block = read('replay\\state-blocks\\' + chunkIndex + '.sqf');
    const payloads = [];
    for (const [first, rows] of block[0] === 362 ? block[2] : block) {
        rows.forEach((v, i) => { payloads[first + i] = v; });
    }
    const events = chunk[6][0] === 'F362' ? chunk[6][2].map(row => row[1]) : chunk[6];
    for (const [, row] of events) {
        if (row[0] !== 's' || row[2] !== 1 || row[3] !== 0) continue;
        // Resolve only the visual channel. Other channels can reference compact column slots.
        const ref = payloads[row[4]];
        const entry = typeof ref === 'number' ? pool[ref] : ref;
        if (!entry || entry[0] !== false) throw Error('Unsupported visual payload at ' + row[1]);
        const state = entry[1];
        let expected = 'foot';
        if (state[10] >= 0) expected = 'driver';
        else if (state[2] === 'INCAPACITATED') expected = 'unconscious';
        else if (state[6]) expected = 'cuffed';
        else if (/^ace_/i.test(state[4])) expected = 'ace-action';
        if (spans.at(-1)?.expected !== expected) spans.push({ time: row[1], expected });
    }
}

const checks = [];
for (let i = 0; i < spans.length; i++) {
    const { time, expected } = spans[i];
    const end = spans[i + 1]?.time ?? manifest[3];
    if (end - time >= 600 && !checks.some(([, name]) => name === expected)) {
        checks.push([Math.floor((time + end - 280) / 2), expected]);
    }
}
if (!['foot', 'driver', 'unconscious'].every(name => checks.some(check => check[1] === name))) {
    throw Error('Fixture source did not supply all expected baseline stages.');
}
const i = entries.findIndex(entry => entry.name === 'init.sqf');
if (i < 0) throw Error('No viewer init.sqf in input.');
const observed = Buffer.concat([
    pbo.unpack(entries[i]),
    Buffer.from('\nDRReviewStages=' + JSON.stringify(checks) + ';\n'),
    fs.readFileSync(path.join(__dirname, 'observe.sqf'))
]);
entries[i] = pbo.member('init.sqf', observed);
fs.mkdirSync(path.dirname(destination), { recursive: true });
pbo.savePbo(destination, entries);
console.log(JSON.stringify(checks));
