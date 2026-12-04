// Optional read-only audit: [] execVM "bellum\audit-grenades.sqf";
// Results use a separate RPT prefix and are not replay packets.
if (!isServer) exitWith {};
if (isNil "BAR_fnc_grenadeClass") then {
    call compile preprocessFileLineNumbers "bellum\grenades.sqf";
};
private _throw = configFile >> "CfgWeapons" >> "Throw";
private _magazines = [];
{
    {if ((toLower _x) find "vn_" == 0) then {_magazines pushBackUnique _x;};}
        forEach getArray (_throw >> _x >> "magazines");
} forEach getArray (_throw >> "muzzles");
private _unknown = 0;
{
    private _ammo = getText (configFile >> "CfgMagazines" >> _x >> "ammo");
    private _key = [_ammo,_x] call BAR_fnc_grenadeClass;
    if (_key == "unknown") then {_unknown = _unknown + 1;};
    diag_log ("BAR_GRENADE_AUDIT|" + str [_x,_ammo,_key]);
} forEach _magazines;
diag_log format ["BAR_GRENADE_AUDIT_END|%1 SOG Throw magazines, %2 unclassified",count _magazines,_unknown];
