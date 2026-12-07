    // Audit the original sender timestamp and content. The separate test event
    // handler can run a frame later. Forward the input without mutating it.
    DR_testPush=BAR_fnc_richPush;
    BAR_fnc_richPush={
        if ((_this select 0) getVariable ["DR_audit",false]) then {
            {["DR_EXPECT",_x] call BAR_fnc_deliveryLog} forEach (_this select 1);
        };
        _this call DR_testPush
    };
if (isServer) then {waitUntil {sleep 0.25;count ((entities "HeadlessClient_F") select {isPlayer _x})>=2};sleep 6};
if (!isServer) then {waitUntil {sleep 0.25;!isNil "BAR_hcCredential" && {count (allUnits select {local _x && {_x getVariable ["labPeer",false]}})>0}}};
private _cars=[];
{
    private _car=createVehicle [_x,[130+_forEachIndex*65,800+100*clientOwner,0],[],0,"CAN_COLLIDE"];
    _cars pushBack _car;
} forEach ["C_Offroad_01_F","C_Hatchback_01_F","C_Van_01_transport_F","C_SUV_01_F"];
private _until=diag_tickTime+18;
waitUntil {sleep 0.15;diag_tickTime>_until || {(_cars findIf {!(_x getVariable ["BAR_vehicleDamageObserver",false]) || {(_x getVariable ["BAR_id",-1])<0} || {count (_x getVariable ["BAR_deliveryLease",[]])!=3}})<0}};
{
    private _car=_x;
    private _id=_car getVariable ["BAR_id",-1];
    diag_log format ["DR_CASE|%1|%2|%3|%4|%5|%6",clientOwner,_id,local _car,_car getVariable ["BAR_vehicleDamageObserver",false],_car getVariable ["BAR_deliveryLease",[]],typeOf _car];
    _car addEventHandler ["Killed",{params ["_v"]; if (local _v) then {diag_log format ["DR_DEATH|%1|%2|%3",clientOwner,_v getVariable ["BAR_id",-1],call BAR_fnc_ms]}}];
    _car setVariable ["DR_audit",true];_car setDamage [1,false];
} forEach _cars;
sleep 0.3;{_x setVariable ["DR_audit",false]} forEach _cars;