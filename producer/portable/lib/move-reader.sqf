DRM366_fnc_readMoves={
    private _data=parseSimpleArray (_this call BR116_fnc_readPage);
    if !((_data param [0,[]]) isEqualTo "M366") exitWith {_data};
    _data params ["_tag","_defs","_keys","_actors"];
    _actors apply {
        _x params ["_id","_m","_g"];
        private _t=0;private _ki=0;private _moves=[];
        {
            private _i=_forEachIndex;private _start=_t+_x;_t=_start+((_m#1)#_i);
            (_defs#((_m#2)#_i)) params ["_cls","_duration","_loop","_native"];
            private _kt=_start;private _knots=[];
            for "_j" from 1 to ((_m#3)#_i) do {
                _kt=_kt+((_m#4)#_ki);_knots pushBack [_kt,(_m#5)#_ki,(_m#6)#_ki];_ki=_ki+1;
            };
            _moves pushBack [_start,_t,_cls,_duration,_loop,_knots,_native];
        } forEach (_m#0);
        _t=0;private _gestures=[];
        {
            private _i=_forEachIndex;private _start=_t+_x;_t=_start+((_g#1)#_i);
            _gestures pushBack [_start,_t,_keys#((_g#2)#_i),_start+((_g#3)#_i),_t+((_g#4)#_i)];
        } forEach (_g#0);
        [_id,[_moves,_gestures]]
    }
};
