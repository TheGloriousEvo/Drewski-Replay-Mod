'use strict';

const fs = require('node:fs');
const path = require('node:path');
const { writePbo } = require('../producer/bake/lib/formats.cjs');

function build(output) {
    const source = path.join(__dirname, 'addon-source');
    const payload = path.join(__dirname, 'payload', 'bellum');
    const files = ['config.cpp', 'fn_start.sqf'].map(name => [name, fs.readFileSync(path.join(source, name))]);
    for (const name of fs.readdirSync(payload).sort()) {
        if (name.endsWith('.sqf') && name !== 'audit-grenades.sqf') {
            files.push(['bellum\\' + name, fs.readFileSync(path.join(payload, name))]);
        }
    }
    const addon = writePbo(files, 'dr_recorder');
    const parent = path.resolve(output);
    fs.mkdirSync(parent, { recursive: true });
    const project = fs.realpathSync(path.join(__dirname, '..'));
    if (!path.relative(project, fs.realpathSync(parent))) {
        throw new Error('Choose a destination outside the project root, or omit it to use the recorder release folder.');
    }
    const destination = path.join(parent, '@DrewskiReplayRecorder');
    const file = path.join(destination, 'addons', 'dr_recorder.pbo');
    const stage = fs.mkdtempSync(path.join(parent, '.recorder-build-'));
    const addons = path.join(stage, 'addons');
    const packed = path.join(addons, 'dr_recorder.pbo');
    try {
        fs.mkdirSync(addons);
        fs.writeFileSync(packed, addon);
        try {
            fs.renameSync(stage, destination);
        } catch (error) {
            if (!fs.existsSync(destination)) throw error;
            if (!fs.existsSync(file) || !fs.readFileSync(file).equals(addon)) {
                throw new Error('A different recorder mod folder already exists. Choose another output folder.');
            }
        }
    } finally {
        if (fs.existsSync(stage)) {
            fs.rmSync(packed, { force: true });
            if (fs.existsSync(addons)) fs.rmdirSync(addons);
            fs.rmdirSync(stage);
        }
    }
    console.log('Server recorder ready at ' + file);
}

if (require.main === module) {
    try {
        if (process.argv.length > 3 || process.argv[2] === '') throw new Error('Usage: node build-recorder.cjs ["output folder"]');
        build(process.argv[2] ?? __dirname);
    } catch (error) {
        console.error(error.message);
        process.exitCode = 1;
    }
}
