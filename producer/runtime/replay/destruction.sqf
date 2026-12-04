// Vehicle destruction is presentation only. Never kill the occupied replay carrier:
// that would eject/kill crew and hand their animation back to native death logic.
BRP_fnc_deleteWreckVisual = {
    params ["_o"];
    private _wreck=_o getVariable ["BRP_vehicleVisual",objNull];
    if (!isNull _wreck) then {
        // Delete effect emitters attached by native/mod scripts, then their owner.
        {if (typeOf _x in ["#particlesource","#lightpoint"]) then {deleteVehicle _x;};} forEach attachedObjects _wreck;
        deleteVehicle _wreck;
    };
    _o setVariable ["BRP_vehicleVisual",objNull];
};
BRP_fnc_vehicleDestruction = {
    params ["_o"];
    if (_o isKindOf "CAManBase") exitWith {};
    private _dead=_o getVariable ["BRP_dead",false];
    private _wreck=_o getVariable ["BRP_vehicleVisual",objNull];
    if (!_dead) exitWith {
        if (!isNull _wreck) then {[_o] call BRP_fnc_deleteWreckVisual; _o hideObject (_o getVariable ["BRP_recordedHidden",false]);};
        _o setVariable ["BRP_destructionFX",false];
        _o setVariable ["BRP_destructionPlayed",false];
    };
    private _effect=(_o getVariable ["BRP_destructionFX",false]) && {call BRP_fnc_transportLive} && {!(_o getVariable ["BRP_destructionPlayed",false])};
    _o setVariable ["BRP_destructionFX",false];
    if (_effect && {!isNull _wreck}) then {
        // An alive=false state can precede the authoritative Killed event.
        // Replace a silent checkpoint wreck once, only when that live event arrives.
        [_o] call BRP_fnc_deleteWreckVisual; _wreck=objNull;
        _o setVariable ["BRP_wreckRetry",-1];
    };
    if (isNull _wreck && {diag_tickTime>=(_o getVariable ["BRP_wreckRetry",-1])}) then {
        _o setVariable ["BRP_wreckRetry",diag_tickTime+2];
        [_o] call BRP_fnc_stopPowertrain;
        [_o] call BRP_fnc_stopEngineAudio;
        private _pos=getPosWorld _o;
        _wreck=createVehicleLocal [typeOf _o,ASLToAGL _pos,[],0,"CAN_COLLIDE"];
        if (!isNull _wreck) then {
            _wreck hideObject true;
            _wreck allowDamage false;
            _wreck setVectorDirAndUp [vectorDir _o,vectorUp _o]; _wreck setPosWorld _pos;
            // No crew/helpers, no driving controller, no free collision simulation.
            {_wreck disableCollisionWith _y;} forEach BRP_actors;
            {if (!isNull _y) then {_y allowDamage false;};} forEach BRP_actors;
            if (_effect) then {[getPosASL _o,500,20] call BRP_fnc_protectBlastArea;};
            _wreck hideObject (_o getVariable ["BRP_recordedHidden",false]);
            _wreck setDamage [1,_effect];
            _wreck enableSimulation false; _wreck setVelocity [0,0,0];
            _wreck setVectorDirAndUp [vectorDir _o,vectorUp _o]; _wreck setPosWorld _pos;
            _wreck hideObject (_o getVariable ["BRP_recordedHidden",false]);
            _o setVariable ["BRP_vehicleVisual",_wreck];
            _o hideObject true;
            if (_effect) then {_o setVariable ["BRP_destructionPlayed",true];};
        } else {diag_log format ["Drewski Replay Mod wreck visual unavailable: %1",typeOf _o];};
    };
    if (_effect && {isNull (_o getVariable ["BRP_vehicleVisual",objNull])}) then {_o setVariable ["BRP_destructionFX",true];};
    // motion.sqf keeps this wreck on the recorded post-impact path on later frames.
};
