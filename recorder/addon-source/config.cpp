class CfgPatches {
    class dr_recorder {
        name = "Drewski Replay Recorder";
        requiredVersion = 2.18;
        requiredAddons[] = {"A3_Functions_F"};
        units[] = {};
        weapons[] = {};
    };
};

class CfgFunctions {
    class DRRecorder {
        class Startup {
            class start {
                file = "\dr_recorder\fn_start.sqf";
                postInit = 1;
            };
        };
    };
};
