// Append only to an isolated client replay fixture with actor 1 on foot near 2 seconds.
uiNamespace setVariable ["BR350_audit",true];
[] spawn {
    disableSerialization;
    private _stages=missionNamespace getVariable ["DRReviewStages",[]];
    private _seatIndex=_stages findIf {(_x select 1)=="driver"};
    private _seatTime=if (_seatIndex>=0) then {(_stages select _seatIndex) select 0} else {7141};
    private _assert={params [["_ok",false,[true]],"_name"];diag_log format ["DR_UI_%1 %2",["FAIL","PASS"] select _ok,_name];};
    private _deadline=diag_tickTime+40;
    waitUntil {uiSleep 0.05; (!isNil "BRP_chunk" && {BRP_chunk>=0} && {!BRP_loading}) || {diag_tickTime>_deadline}};
    if (diag_tickTime>_deadline) exitWith {diag_log "DR_UI_FAIL startup";endMission "END1"};
    DRUI_previousLoad=BRP_fnc_loadTime;
    DRUI_commit=[];
    BRP_fnc_loadTime={
        private _requested=_this select 0;
        _this call DRUI_previousLoad;
        if (BRP_seekTarget<0 && {!BRP_loading}) then {DRUI_commit=[_requested,BRP_time]};
    };
    private _seek={
        params ["_ms"]; DRUI_commit=[]; BRP_playing=false; [_ms] call BRP_fnc_seek;
        private _until=diag_tickTime+12;
        waitUntil {uiSleep 0.03; (count DRUI_commit==2 && {DRUI_commit select 0==_ms}) || {diag_tickTime>_until}};
        [DRUI_commit isEqualTo [_ms,_ms],format ["committed seek %1 result %2",_ms,DRUI_commit]] call _assert;
    };
    [1800] call _seek;
    private _tab={
        isNil {
            [findDisplay 46,15] call BRP_fnc_keyDown;
            [findDisplay 46,15] call BRP_fnc_keyUp;
        };
    };
    call _tab;
    private _d=uiNamespace getVariable ["BRP_controls",displayNull];
    if (isNull _d) exitWith {diag_log format ["DR_UI_FAIL open controls hud=%1 cursor=%2 dialog=%3",BRP_hud,BRP_cursor,dialog];endMission "END1"};
    private _unit=BRP_actors get 1;
    // Populate UI-only rows using the same local object so list height exceeds the viewport.
    private _ctx=BRP_context get 1;
    for "_i" from 100 to 159 do {
        private _copy=+_ctx; private _def=+(_ctx select 1);
        _def set [7,true];_def set [4,format ["Test player %1",_i]];
        _copy set [1,_def]; BRP_context set [_i,_copy];BRP_actors set [_i,_unit];
    };
    private _refresh={_d setVariable ["BRP_navNext",0];[_d] call BRP_fnc_navigationFrame};
    call _refresh;
    private _list=_d displayCtrl 1006;
    _list lbSetCurSel 0; private _selected=BRP_navSelected;
    _list ctrlSetScrollValues [0.8,-1];uiSleep 0.2;
    private _scroll=(ctrlScrollValues _list) select 0;
    for "_i" from 1 to 5 do {call _refresh;uiSleep 0.08};
    [_scroll>0.5 && {abs (((ctrlScrollValues _list) select 0)-_scroll)<0.06} && {BRP_navSelected==_selected},"roster stays scrolled away from selection"] call _assert;
    BRP_actors deleteAt 159;call _refresh;uiSleep 0.1;
    [abs (((ctrlScrollValues _list) select 0)-_scroll)<0.08,"scroll survives roster membership change"] call _assert;
    BRP_navSearch="no matching test player"; call _refresh;
    [lbSize _list==0 && {BRP_navSelected==_selected},"search keeps selection when hidden"] call _assert;
    BRP_navSearch="";call _refresh;uiSleep 0.12;
    [_list lbValue (lbCurSel _list)==_selected,"clearing search restores selection"] call _assert;
    _list ctrlSetScrollValues [_scroll,-1];
    {
        _x params ["_tab","_visible","_hidden"];[_d,_tab] call BRP_fnc_panel;
        [ctrlShown (_d displayCtrl _visible) && {!ctrlShown (_d displayCtrl _hidden)},"panel "+_tab] call _assert;
    } forEach [["lighting",900,1000],["subjects",1200,900],["controls",1300,1200],["players",1000,1300]];
    [_d,"controls"] call BRP_fnc_panel;
    [[_d,safeZoneX+0.1*safeZoneW,safeZoneY+0.2*safeZoneH] call BRP_fnc_uiHit,"controls consume world clicks"] call _assert;
    [_d,"lighting"] call BRP_fnc_panel;
    (_d displayCtrl 913) ctrlSetText "12";(_d displayCtrl 914) ctrlSetText "15";[_d] call BRP_fnc_lightApply;
    [BRP_lightOverride && {(BRP_lightDate select 4)==15},"time preview"] call _assert;
    call BRP_fnc_restoreLight;[!BRP_lightOverride,"restore recorded time"] call _assert;
    (_d displayCtrl 947) ctrlActivate true;uiSleep 0.12;[count BR91_weatherOverride==3,"apply weather"] call _assert;
    (_d displayCtrl 948) ctrlActivate true;uiSleep 0.12;[count BR91_weatherOverride==0,"restore weather"] call _assert;
    [_d,"subjects"] call BRP_fnc_panel;[_d] call DRL_fnc_panelFrame;
    private _team=DRL_teams;(_d displayCtrl 1220) ctrlActivate true;uiSleep 0.1;
    [DRL_teams!=_team,"toggle team lights"] call _assert;(_d displayCtrl 1220) ctrlActivate true;
    [_d,"players"] call BRP_fnc_panel;closeDialog 0;uiSleep 0.15;
    call _tab;_d=uiNamespace getVariable ["BRP_controls",displayNull];call _refresh;
    [BRP_navSelected==_selected && {((ctrlScrollValues (_d displayCtrl 1006)) select 0)>0.45},"reopen preserves roster viewport"] call _assert;
    for "_i" from 100 to 159 do {BRP_actors deleteAt _i;BRP_context deleteAt _i};
    closeDialog 0;BRP_navSelected=1;BRP_selected=1;
    [findDisplay 46,33] call BRP_fnc_keyDown; [findDisplay 46,33] call BRP_fnc_keyUp;
    uiSleep 0.1;
    private _offset=BRP_camPos vectorDiff BRP_followLast;
    [3300] call BRP_fnc_seek; [4100] call BRP_fnc_seek; [2200] call _seek; uiSleep 0.15;
    [BRP_follow==1 && {BRP_navSelected==1},"follow survives chained seeks"] call _assert;
    [(_offset distance (BRP_camPos vectorDiff BRP_followLast))<0.25,"follow camera offset preserved"] call _assert;
    ["gun"] call DRC_fnc_mode;[2800] call _seek;
    [DRC_mode=="gun" && {DRC_subject==1},"gun mount survives seek"] call _assert;
    [_seatTime] call _seek;uiSleep 0.1;
    [DRC_mode=="gun" && {DRC_subject==1} && {!isNull objectParent (BRP_actors get 1)},"gun mount holds identity in an unavailable seat"] call _assert;
    ["vehicle"] call DRC_fnc_mode;
    [DRC_mode=="vehicle" && {DRC_subject==1},"vehicle mount on selected occupant"] call _assert;
    [1800] call _seek;uiSleep 0.1;
    [DRC_mode=="vehicle" && {isNull objectParent (BRP_actors get 1)},"vehicle mount holds while subject is on foot"] call _assert;
    [_seatTime] call _seek;uiSleep 0.15;
    [DRC_mode=="vehicle" && {DRC_host==objectParent (BRP_actors get 1)} && {!isNull DRC_host},"vehicle mount reacquires rebuilt host"] call _assert;
    call BRP_fnc_freeCamera;[BRP_follow==-1 && {DRC_mode=="free"},"explicit manual release"] call _assert;
    diag_log "DR_UI_DONE";endMission "END1";
};
