if (!hasInterface) exitWith {};
enableSaving [false,false];
[] spawn (compile preprocessFileLineNumbers "replay\bootstrap.sqf");
