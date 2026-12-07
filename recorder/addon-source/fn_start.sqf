if (!isDedicated || {!isMultiplayer} || {!isNil "BAR_started"}) exitWith {};
// Let missions with the embedded recorder use their existing startup and client capture.
if (fileExists "bellum\init.sqf" || {fileExists "replay\manifest.sqf"}) exitWith {};

diag_log "DREWSKI_SERVER_RECORDER|Starting server capture";
["\dr_recorder\"] execVM "\dr_recorder\bellum\init.sqf";
