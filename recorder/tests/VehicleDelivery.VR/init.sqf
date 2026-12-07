if (isServer) then {
 labDoors=[];
 for "_i" from 0 to 999 do {
  private _h=createVehicle ["Land_i_House_Small_01_V1_F",[215+(_i mod 40)*22,130+floor (_i/40)*22,0],[],0,"CAN_COLLIDE"];
  _h enableSimulationGlobal false;labDoors pushBack _h;
 };
 labLocals=[];private _g=createGroup west;
 for "_i" from 0 to 39 do {
  private _a=_g createUnit ["B_Soldier_F",[100+_i*2,160,0],[],0,"CAN_COLLIDE"];
  _a allowDamage false;_a disableAI "ALL";labLocals pushBack _a;
 };
 labCar=createVehicle ["C_Offroad_01_F",[110,184,0],[],0,"CAN_COLLIDE"];
 (labLocals select 0) moveInDriver labCar;(labLocals select 1) moveInCargo [labCar,0];
};
if (isServer) then {{addMissionEventHandler [_x,{diag_log format ["LAB_LINK|%1|%2|%3",_this select 0,_this select 2,_this select 4]}]} forEach ["PlayerConnected","PlayerDisconnected"]};
[] execVM "bellum\init.sqf";
waitUntil {sleep 0.2;!isNil "BAR_startTime"};
diag_log format ["LAB_PEER_BOOT|%1",clientOwner];
[] spawn {
call compile preprocessFileLineNumbers "VehicleDestruction.sqf";
};
if (isServer) then {
 private _limit=diag_tickTime+105;
 waitUntil {sleep 0.25;count ((entities "HeadlessClient_F") select {isPlayer _x})>=2 || {diag_tickTime>_limit}};
 private _clients=(entities "HeadlessClient_F") select {isPlayer _x};
 diag_log format ["LAB_PEER_COUNT|%1",count _clients];
 if (count _clients==0) exitWith {diag_log "LAB_FAILED_NO_CLIENT"};
 sleep 4; private _groups=[];
 {
  private _who=owner _x;
  private _g=createGroup west;
  _groups pushBack _g;
  for "_i" from 0 to 19 do {
   private _a=_g createUnit ["B_Soldier_F",[110+_i*3,300+_who*30,0],[],0,"CAN_COLLIDE"];
   _a allowDamage false;_a disableAI "ALL";_a setVariable ["labPeer",true,true];
  };
  _g setGroupOwner _who;
  diag_log format ["LAB_ASSIGN|%1|%2",_who,count units _g];
 } forEach _clients;
  diag_log format ["LAB_NET_IDS|%1|%2",call BAR_fnc_ms,((labLocals select [0,4])+[labCar]) apply {_x getVariable ["BAR_id",-1]}];
 private _handed=false;private _begin=diag_tickTime;private _base=BAR_captureSamples;private _door=0;private _step=0;
 while {diag_tickTime-_begin<50} do {
  private _t=diag_tickTime-_begin;
  if (!_handed && {_t>31}) then {_handed=true;diag_log format ["LAB_HANDOFF|%1",_groups apply {groupOwner _x}];private _owners=_groups apply {groupOwner _x};(_groups select 0) setGroupOwner (_owners select 1);(_groups select 1) setGroupOwner (_owners select 0);};
  if (_door<20 && {_t>_door*2+2}) then {
   _door=_door+1;{_x animate ["Door_1_rot",_door mod 2,true]} forEach (labDoors select [0,20]);
   diag_log format ["LAB_NET_DOOR|%1|%2",call BAR_fnc_ms,_door mod 2];
  };
  if (_t>8 && {_step==0}) then {
    _step=1;(labLocals select 2) setUnconscious true;diag_log format ["LAB_NET_DOWN|%1",call BAR_fnc_ms];
  };
  if (_t>13 && {_step==1}) then {
    _step=2;moveOut (labLocals select 0);moveOut (labLocals select 1);
  };
  if (_t>14 && {_step==2}) then {
    _step=3;(labLocals select 1) moveInDriver labCar;(labLocals select 0) moveInCargo [labCar,0];
    diag_log format ["LAB_NET_SWAP|%1|%2",call BAR_fnc_ms,(crew labCar) apply {_x getVariable ["BAR_id",-1]}];
  };
  if (_t>18 && {_step==3}) then {_step=4;(labLocals select 2) setUnconscious false};
  if (_t>24 && {_step==4}) then {_step=5;(labLocals select 3) allowDamage true;(labLocals select 3) setDamage 1;diag_log format ["LAB_NET_ENDPOSE|%1",call BAR_fnc_ms]};
  {if (_forEachIndex>=4) then {_x setPosATL [100+_forEachIndex*2,160+5*sin(_t*20),0]}} forEach labLocals;
  sleep 0.1;
 };
 diag_log format ["LAB_NET_HZ|%1|%2|%3",(BAR_captureSamples-_base)/(diag_tickTime-_begin),_groups apply {groupOwner _x},_groups apply {count units _x}];
 {_x setGroupOwner 2} forEach _groups;
 sleep 15;diag_log format ["LAB_RETURN|%1|%2",_groups apply {groupOwner _x},_groups apply {count units _x}];
 {diag_log format ["LAB_BASE|%1|%2|%3",_x,_y select 0,count (_y select 1)]} forEach BAR_deliveryPeers;
 diag_log format ["LAB_RECEIVE|%1|%2|%3",BAR_txMetrics,BAR_dropped,BAR_richDropped];
 call BAR_fnc_finishSession;diag_log "LAB_DONE";
} else {
 waitUntil {sleep 0.1;count (allUnits select {local _x && {_x getVariable ["labPeer",false]} && {(_x getVariable ["BAR_id",-1])>=0}})>=20 && {!isNil "BAR_hcCredential"}};
 private _actors=allUnits select {local _x && {_x getVariable ["labPeer",false]}};
 {_x allowDamage false;_x disableAI "ALL"} forEach _actors;private _a=_actors select 0;
  [_a] spawn {
  params ["_a"];sleep 5;
  if (isNil "CBA_fnc_localEvent") exitWith {diag_log "LAB_NO_CBA"};
  private _base=BAR_shotId;
  for "_i" from 1 to 15 do {
   private _p=createVehicle ["Chemlight_green",[120+_i,300+clientOwner*30+10,3],[],0,"CAN_COLLIDE"];
   ["ace_advanced_throwing_throwFiredXEH",[_a,"Throw","ChemlightGreenMuzzle","ChemlightGreenMuzzle","Chemlight_green","Chemlight_green",_p,_a]] call CBA_fnc_globalEvent;
   ["ace_throwableThrown",[_a,_p]] call CBA_fnc_localEvent;
   ["ace_throwableThrown",[_a,_p]] call CBA_fnc_localEvent;
   [_p] spawn {params ["_o"];sleep 4; deleteVehicle _o};
   sleep 0.1;
  };
  diag_log format ["LAB_NET_ACE|%1|%2",clientOwner,BAR_shotId-_base];
 };
 private _id=_a getVariable "BAR_id";
 private _start=diag_tickTime;diag_log format ["LAB_OWNED|%1|%2",clientOwner,_actors apply {_x getVariable ["BAR_id",-1]}];
 while {diag_tickTime-_start<48} do {
  {if (local _x) then {_x allowDamage false;_x setPosATL [110+((_x getVariable ["BAR_id",0]) mod 20)*3,300+clientOwner*30+5*sin (diag_tickTime*20),0]}} forEach (allUnits select {_x getVariable ["labPeer",false]});
  sleep 0.1;
 };
 sleep 8;
 diag_log format ["LAB_CLIENT|%1|%2|%3|%4|%5|%6",clientOwner,BAR_txNext-1,BAR_txBase,BAR_txRows,BAR_txMetrics,BAR_richDropped];
};
