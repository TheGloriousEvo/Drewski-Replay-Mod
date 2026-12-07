'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawnSync } = require('node:child_process');
const { pbo } = require('../../producer/bake/lib/formats.cjs');

const recorder = path.join(__dirname, '..');
const builder = path.join(recorder, 'build-recorder.cjs');
const temp = fs.realpathSync(os.tmpdir());
const output = fs.mkdtempSync(path.join(temp, 'drewski-addon-test-'));
const addon = path.join(output, '@DrewskiReplayRecorder', 'addons', 'dr_recorder.pbo');
const build = () => spawnSync(process.execPath, [builder, output], { encoding: 'utf8' });

try {
    const first = build();
    assert.equal(first.status, 0, first.stderr);
    const { files, props } = pbo(addon);
    assert.deepEqual(props, { prefix: 'dr_recorder' });

    const config = files.get('config.cpp').toString();
    assert.match(config, /file\s*=\s*"\\dr_recorder\\fn_start\.sqf";\s*postInit\s*=\s*1;/);
    assert.doesNotMatch(config, /CfgRemoteExec/);
    const start = files.get('fn_start.sqf').toString();
    assert.match(start, /\["\\dr_recorder\\"\]\s+execVM\s+"\\dr_recorder\\bellum\\init\.sqf"/);

    const bellum = path.join(recorder, 'payload', 'bellum');
    for (const [member, bytes] of files) {
        if (!member.startsWith('bellum/')) continue;
        assert.deepEqual(bytes, fs.readFileSync(path.join(bellum, path.basename(member))));
        for (const [, target] of bytes.toString().matchAll(/"bellum\\([^"]+\.sqf)"/g)) {
            assert.ok(files.has('bellum/' + target), member + ' references a missing script: ' + target);
        }
    }
    assert.ok(files.has('bellum/init.sqf'));
    assert.ok(!files.has('bellum/remoteexec.hpp'));

    const original = fs.readFileSync(addon);
    const repeat = build();
    assert.equal(repeat.status, 0, repeat.stderr);
    assert.deepEqual(fs.readFileSync(addon), original);

    fs.writeFileSync(addon, 'existing deployment');
    const conflict = build();
    assert.equal(conflict.status, 1, conflict.stderr);
    assert.match(conflict.stderr, /different recorder mod folder/);
    assert.equal(fs.readFileSync(addon, 'utf8'), 'existing deployment');
    assert.deepEqual(fs.readdirSync(output), ['@DrewskiReplayRecorder']);

    const checkout = path.join(output, 'checkout');
    const stagedRecorder = path.join(checkout, 'recorder');
    const formatsDir = path.join('producer', 'bake', 'lib');
    fs.mkdirSync(stagedRecorder, { recursive: true });
    fs.mkdirSync(path.join(checkout, formatsDir), { recursive: true });
    fs.copyFileSync(path.join(recorder, '..', formatsDir, 'formats.cjs'), path.join(checkout, formatsDir, 'formats.cjs'));
    for (const entry of ['addon-source', 'payload']) {
        fs.cpSync(path.join(recorder, entry), path.join(stagedRecorder, entry), { recursive: true });
    }
    const stagedBuilder = path.join(stagedRecorder, 'build-recorder.cjs');
    fs.copyFileSync(builder, stagedBuilder);
    const defaultBuild = spawnSync(process.execPath, [stagedBuilder], { cwd: checkout, encoding: 'utf8' });
    assert.equal(defaultBuild.status, 0, defaultBuild.stderr);
    const release = path.relative(output, addon);
    assert.deepEqual(fs.readFileSync(path.join(stagedRecorder, release)), original);
    const rootBuild = spawnSync(process.execPath, [stagedBuilder, checkout], { encoding: 'utf8' });
    assert.equal(rootBuild.status, 1, rootBuild.stderr);
    assert.match(rootBuild.stderr, /outside the project root/);
    assert.ok(!fs.existsSync(path.join(checkout, release)));
    console.log('Server recorder addon build checks passed.');
} finally {
    const scratch = fs.realpathSync(output);
    assert.equal(path.dirname(scratch), temp);
    assert.ok(path.basename(scratch).startsWith('drewski-addon-test-'));
    fs.rmSync(scratch, { recursive: true });
}
