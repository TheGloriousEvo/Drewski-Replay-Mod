// Survey a whole row per fast work block; retain 48-sample transport records.
private _r = (round BAR_terrainRes) max 17 min 1025;
private _step = worldSize / (_r - 1);
["terrain", _r, worldSize] call BAR_fnc_emit;
for "_row" from 0 to (_r - 1) do {
    if (!BAR_running) exitWith {};
    private _captureRow = {
    for "_col" from 0 to (_r - 1) step 48 do {
        if (!BAR_running) exitWith {};
        private _captureBatch = {
        private _z = [];
        private _water = [];
        for "_i" from _col to ((_col + 47) min (_r - 1)) do {
            _z pushBack round ((getTerrainHeightASL [_i * _step, _row * _step]) * 10);
            if (BAR_recordWater) then {
                private _p = [_i * _step, _row * _step, 0];
                _water pushBack (if (surfaceIsWater _p) then { round (((AGLToASL _p) select 2) * 10) } else { -999999 });
            };
        };
        ["height", _row * _r + _col, _z] call BAR_fnc_emit;
        if (BAR_recordWater) then { ["water", _row * _r + _col, _water] call BAR_fnc_emit; };
        };
        call _captureBatch;
        call BAR_fnc_surveyPause;
    };
    };
    if (BAR_surveyFullThrottle || {diag_tickTime < BAR_surveyFastUntil}) then { isNil { call _captureRow; }; } else { call _captureRow; };
};
if (BAR_running) then {
    ["terrainEnd"] call BAR_fnc_emit;
    ["surveyTiming",0,round ((diag_tickTime - BAR_surveyStarted) * 1000),BAR_surveyFastSeconds] call BAR_fnc_emit;
};
