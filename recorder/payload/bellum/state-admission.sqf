// Authenticated state fragments are admitted as a complete revision or not at all.
// This is transport bookkeeping only; it never changes an actor or its animation.
BAR_statePending=createHashMap;
BAR_stateChars=0;
BAR_fnc_expireStates = {
    isNil {
        {
            private _a=BAR_statePending get _x;
            if (diag_tickTime-(_a select 0)>10) then {
                BAR_dropped=BAR_dropped+count (_a select 3);
                ["stateTimeout",count (_a select 3)] call BAR_fnc_lossReason;
                BAR_stateChars=BAR_stateChars-(_a select 4);
                BAR_statePending deleteAt _x;
            };
        } forEach keys BAR_statePending;
    };
};
BAR_fnc_stageState = {
    private _r=_this;
    isNil {
        private _key=str (_r select [2,4]);
        private _a=BAR_statePending getOrDefault [_key,[]];
        if (_a isEqualTo []) then {
            if (count BAR_statePending>=1024 || {BAR_stateChars+count (_r select 8)>4194304}) exitWith {
                BAR_dropped=BAR_dropped+1; ["stateCapacity",1] call BAR_fnc_lossReason;
            };
            _a=[diag_tickTime,_r select 1,_r select 7,createHashMap,0];
            BAR_statePending set [_key,_a];
        };
        private _parts=_a select 3;
        private _part=_r select 6;
        private _old=_parts getOrDefault [_part,[]];
        if (!(_old isEqualTo []) && {_old isEqualTo _r}) exitWith {};
        if (!(_old isEqualTo []) || {(_a select 1)!=(_r select 1)} || {(_a select 2)!=(_r select 7)} || {(_a select 4)+count (_r select 8)>65536} || {BAR_stateChars+count (_r select 8)>4194304}) exitWith {
            private _lost=1+count _parts;
            BAR_dropped=BAR_dropped+_lost; ["stateConflictOrCapacity",_lost] call BAR_fnc_lossReason;
            BAR_stateChars=BAR_stateChars-(_a select 4); BAR_statePending deleteAt _key;
        };
        _parts set [_part,_r];
        _a set [4,(_a select 4)+count (_r select 8)];
        BAR_stateChars=BAR_stateChars+count (_r select 8);
        if (count _parts==(_a select 2)) then {
            private _rows=[];
            for "_i" from 0 to ((_a select 2)-1) do {_rows pushBack (_parts get _i);};
            _rows call BAR_fnc_queueRows;
            BAR_stateChars=BAR_stateChars-(_a select 4); BAR_statePending deleteAt _key;
        };
    };
};
