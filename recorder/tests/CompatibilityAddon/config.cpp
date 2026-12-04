class CfgPatches {
    class DRQA {
        requiredVersion = 2.18;
        requiredAddons[] = {"A3_Soft_F_Offroad_01","A3_Characters_F_BLUFOR"};
        units[] = {"DRQA_Offroad","DRQA_Soldier","DRQA_Vehicle_Replay_Compatibility_Long_Identity_Shared_Prefix_Mobile_Alpha","DRQA_Vehicle_Replay_Compatibility_Long_Identity_Shared_Prefix_Mobile_Bravo","DRQA_Vehicle_Replay_Compatibility_Long_Identity_Shared_Prefix_Mobile_Extra_Long_Extended_Extended_Extended_Extended_Extended_Extended_Extended_Extended_Extended_Extended_Extended_Extended_Extended_Extended_Extended_Carrier"};
        weapons[] = {};
    };
};
class CfgVehicles {
    class C_Offroad_01_F;
    class B_Soldier_F;
    class DRQA_Offroad: C_Offroad_01_F { displayName = "Test offroad"; };
    class DRQA_Soldier: B_Soldier_F { displayName = "Test soldier"; };
    class DRQA_Vehicle_Replay_Compatibility_Long_Identity_Shared_Prefix_Mobile_Alpha: DRQA_Offroad { displayName = "Compatibility fixture alpha"; };
    class DRQA_Vehicle_Replay_Compatibility_Long_Identity_Shared_Prefix_Mobile_Bravo: DRQA_Offroad { displayName = "Compatibility fixture bravo"; };
    class DRQA_Vehicle_Replay_Compatibility_Long_Identity_Shared_Prefix_Mobile_Extra_Long_Extended_Extended_Extended_Extended_Extended_Extended_Extended_Extended_Extended_Extended_Extended_Extended_Extended_Extended_Extended_Carrier: DRQA_Offroad { displayName = "Compatibility fixture extended display label extended display label extended display label extended display label extended display label extended display label extended display label extended display label end"; };
};
