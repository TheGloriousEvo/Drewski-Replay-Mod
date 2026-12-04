// The compact string contains complete nonzero triplets. Native ToBase64 does
// the conversion in one call. The small exception table restores NUL triplets.
DRM366_fnc_base64={
    params ["_block"];
    private _bulk=controlNull ctrlWebBrowserAction ["ToBase64",_block#0];
    private _literal=_block#1;
    if (_literal isEqualTo "") exitWith {_bulk};
    private _planes=(_block select [2]) apply {toArray _x};
    private _gaps=+(_planes#0);
    private _weight=1;
    private _bias=35;
    for "_d" from 1 to (count _planes-1) do {
        _weight=_weight*57; _bias=_bias+35*_weight;
        private _plane=_planes#_d;
        {_gaps set [_forEachIndex,_x+_weight*(_plane#_forEachIndex)]} forEach _gaps;
    };
    private _parts=[];private _at=0;
    {
        private _n=4*(_x-_bias);
        _parts pushBack (_bulk select [_at,_n]);
        _parts pushBack (_literal select [4*_forEachIndex,4]);
        _at=_at+_n;
    } forEach _gaps;
    _parts pushBack (_bulk select [_at]);
    _parts joinString ""
};
