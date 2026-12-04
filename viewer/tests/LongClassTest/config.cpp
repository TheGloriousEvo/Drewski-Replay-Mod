class CfgPatches {
    class DR_LongClassFixture {
        requiredVersion = 2.18;
        requiredAddons[] = {"A3_Soft_F_Offroad_01"};
        units[] = {"DR_CompatibilityTest_Offroad_Long_ThirdParty_Vehicle_Class_Name_0123456789"};
        weapons[] = {};
    };
};
class CfgVehicles {
    class C_Offroad_01_F;
    class DR_CompatibilityTest_Offroad_Long_ThirdParty_Vehicle_Class_Name_0123456789 : C_Offroad_01_F {
        scope = 2;
        displayName = "Replay test offroad";
    };
};
