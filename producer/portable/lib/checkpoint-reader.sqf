DR_portable_fnc_expandCheckpoint = {
    params ["_text"];
    if !((_text select [0,5]) isEqualTo "~DRC1") exitWith {_text};
    private _end = _text find (toString [10]);
    if (_end < 6) then {throw "Invalid replay checkpoint group header"};
    private _group = _text select [5,_end-5];
    private _last = missionNamespace getVariable ["DR_portable_lastCheckpointDictionary",[]];
    if (_last isEqualTo [] || {!((_last#0) isEqualTo _group)}) then {
        private _raw = [format ["checkpoint-dicts\%1.sqf",_group]] call BR116_fnc_readPage;
        _last = [_group, _raw splitString (toString [10])];
        missionNamespace setVariable ["DR_portable_lastCheckpointDictionary",_last];
    };
    private _dict = _last#1;
    private _parts = (_text select [_end+1]) splitString "~";
    if (count _parts mod 2 != 1) then {throw "Invalid replay checkpoint references"};
    for "_i" from 1 to (count _parts - 1) step 2 do {
        private _key = parseNumber (_parts#_i);
        if (_key < 0 || {_key >= count _dict}) then {throw "Invalid replay checkpoint reference"};
        _parts set [_i,_dict#_key];
    };
    _parts joinString ""
};
