BRP_fnc_toggleLighting={params ["_d"]; [_d,if ((_d getVariable ["BRP_panel",""])=="lighting") then {"players"} else {"lighting"}] call BRP_fnc_panel;
};
BRP_fnc_compactLighting={
    params ["_d"];
    private _old=[safeZoneX+0.035*safeZoneW,safeZoneY+0.06*safeZoneH];
    {private _c=_d displayCtrl _x; private _p=ctrlPosition _c;
        _c ctrlSetPosition [safeZoneX+0.025*safeZoneW+((_p select 0)-(_old select 0)),safeZoneY+0.09*safeZoneH+((_p select 1)-(_old select 1)),(_p select 2),(_p select 3)];
        _c ctrlSetFontHeight (0.016*safeZoneH); _c ctrlCommit 0;
    } forEach [900,901,910,911,912,913,914,915,920,921,922,923,924,930,931,932,933,940,941,942,943,944,945,946,947,948];
};
BRP_fnc_uiHit={
    params ["_d","_mx","_my"]; private _hit=false;
    {private _c=_d displayCtrl _x; if (!isNull _c && {ctrlShown _c}) then {private _p=ctrlPosition _c; if (_mx>=(_p select 0) && {_mx<=(_p select 0)+(_p select 2)} && {_my>=(_p select 1)} && {_my<=(_p select 1)+(_p select 3)}) exitWith {_hit=true;};};} forEach [100,800,850,900,1000,1050,1100,1200,1300];
    _hit
};
BRP_fnc_compactTimeline={
    params ["_d","_interactive"];
    {
        _x params ["_id","_cx","_cy","_w","_h"];
        private _c=_d displayCtrl _id;
        _c ctrlSetPosition [safeZoneX+_cx*safeZoneW,safeZoneY+_cy*safeZoneH,_w*safeZoneW,_h*safeZoneH];
        _c ctrlSetFontHeight (0.016*safeZoneH); _c ctrlCommit 0;
    } forEach [[100,0.025,0.875,0.95,0.113],[101,0.037,0.881,0.926,0.023],[102,0.037,0.909,0.926,0.017],[105,0.037,0.929,0.926,0.014],[103,0.037,0.975,0.926,0.012],[104,0.037,0.95,0.926,0.02]];
    (_d displayCtrl 100) ctrlSetBackgroundColor [0.018,0.027,0.033,0.92];
    (_d displayCtrl 103) ctrlSetFontHeight (0.012*safeZoneH);
    (_d displayCtrl 105) ctrlSetFontHeight (0.012*safeZoneH);
    if (_interactive) then {
        { _x params ["_id","_cx","_w"];
            private _c=_d displayCtrl _id; _c ctrlSetPosition [safeZoneX+_cx*safeZoneW,safeZoneY+0.949*safeZoneH,_w*safeZoneW,0.022*safeZoneH]; _c ctrlSetFontHeight (0.016*safeZoneH); _c ctrlCommit 0;
        } forEach [[117,0.315,0.25],[110,0.037,0.075],[111,0.118,0.06],[112,0.184,0.028],[113,0.218,0.028],[114,0.252,0.043],[115,0.837,0.06],[116,0.903,0.06]];
        (_d displayCtrl 112) ctrlSetTooltip "Zoom timeline in (also mouse wheel over the timeline)";
        (_d displayCtrl 113) ctrlSetTooltip "Zoom timeline out";
        (_d displayCtrl 114) ctrlSetTooltip "Fit the complete replay duration";
    };
};
