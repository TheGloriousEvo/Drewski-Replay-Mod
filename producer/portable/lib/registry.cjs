'use strict';
const assert = require('node:assert/strict');
const limits = Object.freeze({Upper: 16384, Stance: 8192, Full: 128});
const mounts = Object.freeze([['','missions\\__cur_sp.'], ['M','mpmissions\\__cur_mp.']]);
const xml = keys => '<?xml version="1.0" encoding="utf-8"?><Project name="DrewskiReplay"><Package name="Replay"><Container name="Animations">'+keys.join('')+'</Container></Package></Project>';
const key = (name, value) => '<Key ID="'+name+'"><Original>'+value+'</Original></Key>';
const storage = (mask, ix) => {
  assert(Object.hasOwn(limits,mask) && ix>=0 && ix<limits[mask], 'Reusable animation slot limit reached for '+mask);
  return mask[0]+ix.toString(36);
};
const className = (slot, mode='') => 'DR'+slot+(mode?'_M':'');
const keyName = (slot, mode='') => 'STR_DD_'+mode+slot;
// Including the payload in the basename prevents native Arma RTM reuse between unrelated replays.
const fileName = hash => 'r'+hash.slice(0,32)+'.rtm';
module.exports={limits,mounts,xml,key,storage,className,keyName,fileName};
