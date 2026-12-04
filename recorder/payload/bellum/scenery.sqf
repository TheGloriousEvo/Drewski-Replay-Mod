// Static terrain objects only. No simulation objects are created by the survey.
private _models = createHashMap;
private _counts = [0,0,0,0];
private _limited = false;
private _tile = BAR_sceneryTile;
// Coprime traversal visits every tile once, spreading early coverage over the map.
private _side = ceil (worldSize / _tile);
private _total = _side * _side;
private _stride = (floor (_total * 0.618)) max 1;
private _gcd = { params ["_a","_b"]; while {_b != 0} do { private _r = _a mod _b; _a = _b; _b = _r; }; _a };
while {([_stride,_total] call _gcd) != 1} do { _stride = _stride + 1; };
private _cursor = 0;
private _done = 0;
["sceneryStart",2,_total] call BAR_fnc_emit;
for "_ordinal" from 0 to (_total - 1) do {
        if (!BAR_running) exitWith {};
        private _captureTile = {
        private _tx = _cursor mod _side;
        private _ty = floor (_cursor / _side);
        _cursor = (_cursor + _stride) mod _total;
        private _cx = (_tx + 0.5) * _tile;
        private _cy = (_ty + 0.5) * _tile;
        {
            private _kind = _forEachIndex;
            private _limit = [BAR_buildingLimit,BAR_treeLimit,BAR_extraSceneryLimit,BAR_extraSceneryLimit] select _kind;
            if (_kind == 1 && {BAR_allTrees}) then { _limit = 1e12; };
            if ((_counts select _kind) < _limit) then {
                private _objects = nearestTerrainObjects [[_cx,_cy,0],_x,_tile * 0.72,false,true];
                _objects = _objects select {
                    private _p = _x modelToWorldWorld [0,0,0];
                    floor ((_p select 0) / _tile) == _tx && {floor ((_p select 1) / _tile) == _ty} && {!isObjectHidden _x} && {_kind != 2 || {private _model = toLower ((getModelInfo _x) select 1); (_model find "rock" >= 0) || {_model find "stone" >= 0} || {_model find "cliff" >= 0}}}
                };
                // Reserve each tile's share so dense edge forests cannot consume
                // the entire tree budget before inland tiles are visited.
                if (_kind == 1 && {!BAR_allTrees}) then {
                    private _quota = floor (_limit / _total) + (if (_ordinal < (_limit mod _total)) then {1} else {0});
                    private _available = count _objects;
                    if (_available > _quota) then {
                        _limited = true;
                        private _picked = [];
                        if (_quota > 0) then {
                            for "_sample" from 0 to (_quota - 1) do { _picked pushBack (_objects select (floor ((_sample + 0.5) * _available / _quota))); };
                        };
                        _objects = _picked;
                    };
                };
                {
                    private _o = _x;
                    private _origin = _o modelToWorldWorld [0,0,0];
                    // Tile ownership avoids duplicate instances without a map-sized ID set.
                    if (floor ((_origin select 0) / _tile) == _tx && {floor ((_origin select 1) / _tile) == _ty} && {!isObjectHidden _o}) then {
                        if ((_counts select _kind) < _limit) then {
                            private _key = str [_kind,(getModelInfo _o) select 1];
                            private _id = _models getOrDefault [_key,-1];
                            private _basis = [[1,0,0],[0,1,0],[0,0,1]] apply { (_o modelToWorldWorld _x) vectorDiff _origin };
                            if (_id < 0) then {
                                _id = count _models; _models set [_key,_id];
                                ["asset",_id,toArray (((getModelInfo _o) select 0) select [0,128])] call BAR_fnc_emit;
                                private _bb = 0 boundingBoxReal _o;
                                private _a = _bb select 0; private _b = _bb select 1;
                                for "_axisIndex" from 0 to 2 do { _b set [_axisIndex,(_b select _axisIndex) max ((_a select _axisIndex) + 0.1)]; };
                                private _n = if (_kind in [0,2]) then {6} else {0};
                                ["shape",_id,_kind,(_a + _b) apply {round (_x * 10)},_n] call BAR_fnc_emit;
                                if (_n > 0) then {
                                    private _axis = _basis select 2;
                                    private _axisSq = (_axis vectorDotProduct _axis) max 0.0001;
                                    for "_j" from 0 to (_n - 1) do {
                                        private _row = [];
                                        for "_i" from 0 to (_n - 1) do {
                                            private _lx = (_a select 0) + (_i + 0.5) / _n * ((_b select 0) - (_a select 0));
                                            private _ly = (_a select 1) + (_j + 0.5) / _n * ((_b select 1) - (_a select 1));
                                            private _top = _o modelToWorldWorld [_lx,_ly,(_b select 2) + 5];
                                            private _bottom = _o modelToWorldWorld [_lx,_ly,(_a select 2) - 1];
                                            private _hits = lineIntersectsSurfaces [_top,_bottom,objNull,objNull,true,16,"GEOM","VIEW",true];
                                            private _hit = _hits findIf {(_x select 2) isEqualTo _o || {(_x select 3) isEqualTo _o}};
                                            _row pushBack (if (_hit < 0) then {-999999} else {round (((((_hits select _hit) select 0) vectorDiff _origin) vectorDotProduct _axis) / _axisSq * 10)});
                                        };
                                        ["roof",_id,_j,_row] call BAR_fnc_emit;
                                        call BAR_fnc_surveyPause;
                                    };
                                };
                            };
                            private _bx = _basis select 0;
                            private _scale = vectorMagnitude _bx;
                            private _angle = (_bx select 1) atan2 (_bx select 0);
                            private _c = (cos _angle) * _scale;
                            private _s = (sin _angle) * _scale;
                            private _expected = [[_c,_s,0],[-_s,_c,0],[0,0,_scale]];
                            private _compact = _kind == 1 && {_scale >= (1 / 4096)} && {_scale <= (65535 / 4096)};
                            if (_compact) then {
                                for "_axis" from 0 to 2 do {
                                    for "_component" from 0 to 2 do {
                                        if (abs (((_basis select _axis) select _component) - ((_expected select _axis) select _component)) > 0.0002) then { _compact = false; };
                                    };
                                };
                            };
                            if (_compact) then {
                                ["tree",_id,_origin apply {round (_x * 10)},(round (((_angle + 360) mod 360) / 360 * 65536)) mod 65536,round (_scale * 4096)] call BAR_fnc_emit;
                            } else {
                                ["scenery",_id,_origin apply {round (_x * 10)},_basis apply {_x apply {round (_x * 10000)}}] call BAR_fnc_emit;
                            };
                            _counts set [_kind,(_counts select _kind) + 1];
                        } else { _limited = true; };
                    };
                    if (_forEachIndex % 16 == 15) then { call BAR_fnc_surveyPause; };
                } forEach _objects;
            } else { _limited = true; };
            call BAR_fnc_surveyPause;
        } forEach [["HOUSE","BUILDING","CHURCH","CHAPEL","BUNKER","FORTRESS","FUELSTATION","HOSPITAL","RUIN","WATERTOWER"],["TREE","SMALL TREE","BUSH"],["ROCK","ROCKS","HIDE"],["FENCE","WALL"]];
        if (BAR_recordRoads) then {
            {private _rp = getPosWorld _x;if (floor ((_rp select 0)/_tile)==_tx && {floor ((_rp select 1)/_tile)==_ty}) then {
                private _ri = getRoadInfo _x;if (count _ri >= 9) then {private _width = _ri select 1;if (_width > 0 && {_width < 100}) then {
                    ["road",if ((_ri select 0) in ["TRACK","TRAIL"]) then {1} else {0},round (_width*10),(_ri select 6) apply {round (_x*10)},(_ri select 7) apply {round (_x*10)},_ri select 8] call BAR_fnc_emit;
                };};
            };} forEach ([_cx,_cy,0] nearRoads (_tile*0.72));
        };
        _done = _done + 1;
        if (_done mod 8 == 0 || {_done == _total}) then { ["sceneryProgress",_done,_total,_counts,if (_limited) then {1} else {0}] call BAR_fnc_emit; };
        };
        if (BAR_surveyFullThrottle || {diag_tickTime < BAR_surveyFastUntil}) then { isNil { call _captureTile; }; } else { call _captureTile; };
        call BAR_fnc_surveyPause;
};
if (BAR_running) then {
    ["sceneryEnd",_counts,if (_limited) then {1} else {0}] call BAR_fnc_emit;
    ["surveyTiming",1,round ((diag_tickTime - BAR_surveyStarted) * 1000),BAR_surveyFastSeconds] call BAR_fnc_emit;
};

