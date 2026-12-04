uiNamespace setVariable ["BR350_audit",true];
[] spawn {
    private _end=diag_tickTime+35;
    waitUntil {uiSleep 0.05; (!isNil "BRP_chunk" && {BRP_chunk>=0} && {!BRP_loading}) || {diag_tickTime>_end}};
    if (diag_tickTime>_end) exitWith {diag_log "DR_VIEW_FAIL startup"; endMission "END1"};
    private _ace=isClass (configFile >> "CfgPatches" >> "ace_main");
    private _actor=objNull;
    BRP_selected=1; BRP_navSelected=1;
    private _stages=DRReviewStages;
    {
        _x params ["_seek","_expected"];
        BRP_playing=false;
        [_seek,false] call BRP_fnc_seek;
        _end=diag_tickTime+35;
        waitUntil {uiSleep 0.02; (!BRP_loading && {BRP_seekTarget<0} && {abs (BRP_time-_seek)<180}) || {diag_tickTime>_end}};
        if (BRP_loading || {BRP_seekTarget>=0} || {abs (BRP_time-_seek)>=180}) exitWith {diag_log format ["DR_VIEW_FAIL seek %1 landed at %2",_seek,BRP_time]};
        _actor=BRP_actors getOrDefault [1,objNull];
        if (isNull _actor) exitWith {diag_log format ["DR_VIEW_FAIL actor %1 present %2",_seek,keys BRP_actors]};
        BRP_camPos=getPosASLVisual _actor vectorAdd [1,-3,1.4]; BRP_camera setPosASL BRP_camPos;
        BRP_playing=true;
        _end=diag_tickTime+5;
        waitUntil {uiSleep 0.02; BRP_time>=_seek+250 || {diag_tickTime>_end}};
        BRP_playing=false;
        if (BRP_time<_seek+250) exitWith {diag_log format ["DR_VIEW_FAIL paused playhead at %1",BRP_time]};
        _actor=BRP_actors getOrDefault [1,objNull];
        private _v=[((BRP_context get 1) select 3) select 0] call BRP_fnc_payload;
        private _correct=switch (_expected) do {
            case "driver": {!isNull objectParent _actor && {_v select 10==2}};
            case "unconscious": {_v select 2=="INCAPACITATED" && {(_v select 5)==_ace}};
            case "cuffed": {_v select 6};
            case "ace-action": {toLower animationState _actor find "ace_"==0};
            default {isNull objectParent _actor && {animationState _actor!=""}};
        };
        if (_ace && {!("ACE_fieldDressing" in items _actor)}) then {_correct=false};
        private _longClass = "DR_CompatibilityTest_Offroad_Long_ThirdParty_Vehicle_Class_Name_0123456789";
        if (_expected == "driver" && {isClass (configFile >> "CfgVehicles" >> _longClass)}) then {
            private _host = typeOf objectParent _actor;
            diag_log format ["DR_VIEW_VEHICLE_CLASS %1",_host];
            if (_host != _longClass) then {_correct=false};
        };
        diag_log format ["DR_VIEW_ROW %1",[_ace,_seek,round BRP_time,count BRP_actors,typeOf _actor,animationState _actor,gestureState _actor,!isNull objectParent _actor,_v select 2,_v select 5,_v select 6,"ACE_fieldDressing" in items _actor,_expected,_correct]];
        if (!_correct) then {diag_log format ["DR_VIEW_FAIL %1 at %2",_expected,_seek]};
    } forEach _stages;
    diag_log "DR_VIEW_DONE"; endMission "END1";
};
