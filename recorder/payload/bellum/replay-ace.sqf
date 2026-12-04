// Optional read-only ACE adapter. Polling remains the fallback, no ACE dependency.
// Sources: ACE docs/wiki/framework/events-framework.md and captives setHandcuffed.
if (isNil "CBA_fnc_addEventHandler") exitWith {};
{
    [_x, {
        params ["_unit"];
        if (!BAR_recordReplayState || {isNull _unit} || {!local _unit}) exitWith {};
        private _id = _unit getVariable ["BAR_id",-1];
        if (_id < 0) exitWith {};
        private _rows = [call BAR_fnc_ms,_id,0,[_unit] call BAR_fnc_richVisual] call BAR_fnc_richFragments;
        if (count _rows > 0) then {[_unit,_rows] call BAR_fnc_richPush;};
    }] call CBA_fnc_addEventHandler;
} forEach ["ace_unconscious","ace_captiveStatusChanged"];
