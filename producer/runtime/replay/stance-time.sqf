// Each interval stores millisecond offsets on a uniform replay-time grid.
// Times outside a stance adjustment return immediately on the normal play path.
BR112_stanceTracks = createHashMapFromArray (parseSimpleArray loadFile "replay\stance-times.sqf");
BR112_fnc_stanceTime = {
    params ["_actor","_time"];
    private _windows = BR112_stanceTracks getOrDefault [_actor getVariable ["BRP_id",-1],[]];
    if (_windows isEqualTo []) exitWith {_time};
    private _n = count _windows;
    private _i = _actor getVariable ["BR112_nextStance",0];
    if ((_i > 0 && {_time <= ((_windows select (_i-1)) select 1)}) ||
        {_i < _n && {_time > ((_windows select _i) select 1)}}) then {
        // Find the first interval ending at or after this instant, including seeks.
        private _lo=0; private _hi=_n;
        while {_lo<_hi} do {
            private _mid=floor ((_lo+_hi)/2);
            if (((_windows select _mid) select 1)<_time) then {_lo=_mid+1} else {_hi=_mid};
        };
        _i=_lo;
        _actor setVariable ["BR112_nextStance",_i];
    };
    if (_i>=_n) exitWith {_time};
    (_windows select _i) params ["_start","_end","_offsets"];
    if (_time<=_start || {_time>=_end}) exitWith {_time};
    private _at=(_time-_start)/(_end-_start)*(count _offsets-1);
    private _j=(floor _at) min (count _offsets-2);
    _time+(_offsets select _j)+((_offsets select (_j+1))-(_offsets select _j))*(_at-_j)
};
