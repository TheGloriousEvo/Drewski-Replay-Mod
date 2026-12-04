// World and lifecycle capture only. Playback checkpoints are reconstructed offline.
["replaySchema",1,BAR_replayInterval,15000,BAR_replayEquipmentInterval] call BAR_fnc_emit;
BAR_respawnLinks = [];
addMissionEventHandler ["EntityKilled", {
    params ["_unit","_killer","_instigator",["_useEffects",true]];
    private _id = _unit getVariable ["BAR_id",-1];
    if (_id >= 0) then {["killed",call BAR_fnc_ms,_id,_killer getVariable ["BAR_id",-1],_useEffects] call BAR_fnc_queue;};
}];
addMissionEventHandler ["EntityRespawned", {
    params ["_new","_old"];
    BAR_respawnLinks pushBack [_new,_old getVariable ["BAR_id",-1],call BAR_fnc_ms];
}];
private _environment = [];
private _nextBoundary = 0;
while {BAR_running} do {
    private _t = call BAR_fnc_ms;
    private _state = [date,timeMultiplier,round (overcast*1000),fogParams,round (rain*1000),wind,round (waves*1000),round (lightnings*1000)];
    if !(_state isEqualTo _environment) then {
        if (([_t,-1,3,_state] call BAR_fnc_richFragments) call BAR_fnc_queueRows) then {_environment = _state;};
    };
    if (_t >= _nextBoundary) then {
        ["replayBoundary",_t,15000] call BAR_fnc_queue;
        _nextBoundary = (floor (_t / 15000) + 1)*15000;
    };
    private _links = [];
    isNil {_links = BAR_respawnLinks; BAR_respawnLinks = [];};
    {
        _x params ["_new","_oldId","_when"];
        private _newId = _new getVariable ["BAR_id",-1];
        if (_newId >= 0) then {["respawn",_when,_newId,_oldId] call BAR_fnc_queue;} else {
            if (!isNull _new && {_t - _when < 10000}) then {BAR_respawnLinks pushBack _x;} else {
                ["respawnUnresolved",_when,_oldId] call BAR_fnc_queue;
            };
        };
    } forEach _links;
    sleep 1;
};
