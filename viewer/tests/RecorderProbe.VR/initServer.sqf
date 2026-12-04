// Development scenario. Run on the VR terrain, never in a live mission.
[] spawn {
    waitUntil {sleep 0.1; !isNil "BAR_fnc_finishSession" && {!isNil "BAR_fnc_hook"}};
    private _group = createGroup west;
    private _unit = _group createUnit ["B_Soldier_F",[104,108,0],[],0,"NONE"];
    private _longClass = "DR_CompatibilityTest_Offroad_Long_ThirdParty_Vehicle_Class_Name_0123456789";
    private _carClass = if (isClass (configFile >> "CfgVehicles" >> _longClass)) then {_longClass} else {"C_Offroad_01_F"};
    private _car = createVehicle [_carClass,[110,108,0],[],0,"NONE"];
    diag_log format ["DR_REVIEW_VEHICLE_CLASS %1",typeOf _car];
    _unit disableAI "PATH";
    private _timeout = diag_tickTime + 25;
    waitUntil {sleep 0.1; ((_unit getVariable ["BAR_id",-1]) >= 0 && {(_car getVariable ["BAR_id",-1]) >= 0} && {_unit getVariable ["BAR_hooked",false]}) || {diag_tickTime > _timeout}};
    private _ace = isClass (configFile >> "CfgPatches" >> "ace_main");
    diag_log format ["DR_REVIEW_CONFIG %1",[_ace,isClass (configFile >> "CfgPatches" >> "cba_main"),_unit getVariable ["BAR_id",-1],_car getVariable ["BAR_id",-1]]];
    if (_ace) then {_unit addItem "ACE_fieldDressing"};
    _unit addEventHandler ["FiredMan",{diag_log format ["DR_REVIEW_FIRED %1",_this select [1,5]]}];
    private _dummy = (createGroup east) createUnit ["O_Soldier_F",[104,138,0],[],0,"NONE"];
    removeAllWeapons _dummy;
    _dummy disableAI "MOVE";
    _dummy allowDamage false;
    _unit setDir 0;
    _unit setBehaviour "COMBAT";
    _unit setUnitPos "MIDDLE";
    _unit reveal [_dummy,4];
    _unit doTarget _dummy;
    _unit doFire _dummy;
    sleep 4;
    _unit forceWeaponFire [currentMuzzle _unit,currentWeaponMode _unit];
    sleep 1.8;
    deleteVehicle _dummy;
    _unit moveInDriver _car;
    _car engineOn true;
    sleep 1.2;
    diag_log format ["DR_REVIEW_SEAT %1",[(objectParent _unit) == _car,assignedVehicleRole _unit,[_unit] call BAR_fnc_richVisual]];
    moveOut _unit;
    if (_ace && {!isNil "ace_medical_fnc_setUnconscious"}) then {
        [_unit,true,15,true] call ace_medical_fnc_setUnconscious;
    } else {_unit setUnconscious true};
    sleep 2;
    diag_log format ["DR_REVIEW_UNCON %1",[_unit] call BAR_fnc_richVisual];
    if (_ace && {!isNil "ace_medical_fnc_setUnconscious"}) then {
        [_unit,false] call ace_medical_fnc_setUnconscious;
    } else {_unit setUnconscious false};
    sleep 2.5;
    if (_ace) then {
        ["ace_captives_setHandcuffed",[_unit,true],_unit] call CBA_fnc_targetEvent;
        sleep 1.5;
        diag_log format ["DR_REVIEW_CUFF %1",[_unit] call BAR_fnc_richVisual];
        ["ace_captives_setHandcuffed",[_unit,false],_unit] call CBA_fnc_targetEvent;
    };
    sleep 2;
    call BAR_fnc_finishSession;
    diag_log format ["DR_REVIEW_DONE %1",[BAR_dropped,BAR_captureSamples,BAR_seq]];
};
