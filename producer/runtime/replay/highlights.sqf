// Index in replay time. A pause keeps the trail stationary and a seek selects a fresh index.
BRP_traceBuckets=createHashMap;
BRP_bulletLines=false;
BRP_arcLines=false;
BRP_fnc_buildTraceIndex={
    params ["_events","_paths","_start"];
    private _index=createHashMap;
    private _tracers=createHashMap;
    {
        if ((_x select 0)=="f" && {(_x select 3) in ["shot","turretShot"]} && {count _x>=12}) then {
            private _mag=configFile >> "CfgMagazines" >> (_x select 10);
            private _ammo=configFile >> "CfgAmmo" >> (_x param [12,getText (_mag >> "ammo")]);
            private _every=getNumber (_mag >> "tracersEvery");
            private _key=_x select 4;
            private _seq=parseNumber ((_key splitString ":") param [1,"0"]);
            if (_every>0 && {_seq mod _every==0} && {toLower getText (_ammo >> "simulation")=="shotbullet"}) then {
                private _model=toLower getText (_ammo >> "model");
                private _color=if (_model find "green">=0) then {[0.45,1,0.24,1]} else {if (_model find "red">=0) then {[1,0.25,0.12,1]} else {[1,0.8,0.36,1]}};
                _tracers set [_key,[(_x select 1)+1000*(getNumber (_ammo >> "tracerStartTime") max 0),(_x select 1)+1000*(getNumber (_ammo >> "tracerEndTime") max 0.08),_color]];
            };
        };
    } forEach _events;
    private _add={
        params ["_from","_until","_a","_b","_arc",["_tracer",[]]];
        if (_until<=_from) exitWith {};
        private _tail=if (_arc) then {1000} else {180};
        private _first=floor ((_from max _start)/250);
        private _last=floor (((_until+_tail) min (_start+BRP_interval-1))/250);
        private _speed=(_a vectorDistance _b)*1000/(_until-_from);
        private _fast=if (_arc) then {20} else {600}; private _medium=if (_arc) then {8} else {250};
        private _color=if (_speed>=_fast) then {[0.2,1,0.3,0.95]} else {if (_speed>=_medium) then {[1,0.83,0.1,0.95]} else {[1,0.22,0.15,0.95]}};
        private _line=[_from,_until,[_a] call BRP_fnc_worldPosition,[_b] call BRP_fnc_worldPosition,_arc,_tail,_color,_tracer];
        for "_slot" from _first to _last do {
            private _items=_index getOrDefault [_slot,[]];
            _items pushBack _line; _index set [_slot,_items];
        };
    };
    {
        if ((_x select 0)=="f" && {(_x select 3)=="flight"}) then {
            [_x select 5,_x select 6,_x select 7,_x select 8,false,_tracers getOrDefault [_x select 4,[]]] call _add;
        };
    } forEach _events;
    {
        private _points=_x select 6;
        for "_i" from 1 to (count _points-1) do {
            private _a=_points select (_i-1); private _b=_points select _i;
            [_a select 0,_b select 0,_a select 1,_b select 1,true] call _add;
        };
    } forEach _paths;
    _index
};
BRP_fnc_drawHighlights={
    {
        _x params ["_from","_until","_a","_b","_arc","_tail","_color","_tracer"];
        if (count _tracer==3 && {BRP_time>=(_tracer select 0)} && {BRP_time<(_tracer select 1)} && {BRP_time>=_from && {BRP_time<_until}}) then {
            private _delta=_b vectorDiff _a;
            private _head=_a vectorAdd (_delta vectorMultiply ((BRP_time-_from)/(_until-_from)));
            private _back=_head vectorDiff (_delta vectorMultiply (((BRP_time-_from) min 7)/(_until-_from)));
            drawLine3D [ASLToAGL _back,ASLToAGL _head,_tracer select 2];
        };
        if ((if (_arc) then {BRP_arcLines} else {BRP_bulletLines}) && {BRP_time>=_from} && {BRP_time<_until+_tail}) then {
            private _dt=_until-_from;
            private _direction=_b vectorDiff _a;
            private _head=((BRP_time-_from)/_dt) min 1;
            private _back=((BRP_time-_tail-_from)/_dt) max 0;
            drawLine3D [ASLToAGL (_a vectorAdd (_direction vectorMultiply _back)),ASLToAGL (_a vectorAdd (_direction vectorMultiply _head)),_color];
        };
    } forEach (BRP_traceBuckets getOrDefault [floor (BRP_time/250),[]]);
};


