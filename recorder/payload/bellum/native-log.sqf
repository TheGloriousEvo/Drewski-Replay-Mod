// Optional server-only transport. Native worker owns compression and file IO.
BAR_nativeEnabled=false; BAR_nativePending=[]; BAR_nativeState=[];
BAR_nativeLast=[-1,-1]; BAR_nativeFromWriter=false; BAR_nativeNextPoll=0;
BAR_nativeFinalizing=false; BAR_nativeFault=false;
BAR_fnc_nativeParse={params ["_text"];if ((_text select [0,1])!="[") exitWith {[]};parseSimpleArray _text};
// Public installs produce a server RPT with no native extension prerequisite.
private _mode=missionNamespace getVariable ["BAR_logBackend","rpt"];
if (_mode!="rpt") then {
    private _response="bellum_logger85" callExtension ("open|"+worldName+"_"+missionName);
    private _state=[_response] call BAR_fnc_nativeParse;
    if (count _state>=11 && {(_state select 0)==0} && {(_state select 1)==1}) then {
        BAR_nativeEnabled=true;BAR_nativeState=_state;BAR_nativeTicket=_state select 2;
        diag_log format ["BELLUM_NATIVE85|opened|%1",_state];
    } else {diag_log format ["BELLUM_NATIVE85|unavailable|RPT fallback selected at session start|%1",_response];};
};
BAR_fnc_nativeWrite={
    params ["_number","_text"];
    private _verb=if (BAR_nativeFinalizing) then {"finishData"} else {"data"};
    private _response="bellum_logger85" callExtension (_verb+"|"+BAR_nativeTicket+"|"+_number+"|BAR1|"+_text);
    private _state=[_response] call BAR_fnc_nativeParse;
    if (count _state<11) exitWith {BAR_nativeFault=true;["nativeInvalidReply",1,[]] call BAR_fnc_deliveryNote;false};
    BAR_nativeState=_state;
    if ((_state select 0)==0) exitWith {BAR_nativeLast=+(_state select 3);true};
    if ((_state select 0)==1) then {["nativeBackpressure",1,[_state select 5]] call BAR_fnc_deliveryNote;} else {
        BAR_nativeFault=true;["nativeIOOrProtocol",1,[_state select 0,_state select 1,_state select 9]] call BAR_fnc_deliveryNote;
    };
    false
};
BAR_fnc_commitLogged={
    if (count _this==0) exitWith {};
    if (BAR_nativeEnabled) then {BAR_nativePending pushBack [+BAR_nativeLast,+_this];} else {{_x call BAR_fnc_txCommit;} forEach _this;};
};
BAR_fnc_nativePoll={
    if (!BAR_nativeEnabled || {diag_tickTime<BAR_nativeNextPoll}) exitWith {};
    BAR_nativeNextPoll=diag_tickTime+0.05;
    private _state=["bellum_logger85" callExtension ("status|"+BAR_nativeTicket)] call BAR_fnc_nativeParse;
    if (count _state<11) exitWith {BAR_nativeFault=true;["nativeInvalidStatus",1,[]] call BAR_fnc_deliveryNote;};
    BAR_nativeState=_state;private _durable=_state select 4;private _n=0;
    {
        private _want=_x select 0;
        if ((_want select 0)>(_durable select 0) || {(_want select 0)==(_durable select 0) && {(_want select 1)>(_durable select 1)}}) exitWith {};
        {_x call BAR_fnc_txCommit;} forEach (_x select 1);_n=_n+1;
    } forEach BAR_nativePending;
    if (_n>0) then {BAR_nativePending deleteRange [0,_n];};
    if ((_state select 1)==3) then {BAR_nativeFault=true;["nativeWorkerFailure",1,[_state select 9,_state select 5]] call BAR_fnc_deliveryNote;};
    if (BAR_nativeFault && {BAR_accepting}) then {
        // A disk/protocol failure is visible in logs, never falsely acknowledged.
        BAR_accepting=false;BAR_running=false;publicVariable "BAR_accepting";
        diag_log format ["BELLUM_NATIVE85|capture stopped after writer failure|%1",_state];
    };
};
BAR_fnc_nativeClose={
    if (!BAR_nativeEnabled) exitWith {};
    BAR_nativeNextPoll=0;call BAR_fnc_nativePoll;
    diag_log format ["BELLUM_NATIVE85|close requested|serverPending=%1|%2",count BAR_queue,
        "bellum_logger85" callExtension ("close|"+BAR_nativeTicket)];
};
