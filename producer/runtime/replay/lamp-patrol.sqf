private _rigs=[];
private _nextScan=0;
while {BRP_running} do {
 if (diag_tickTime>=_nextScan) then {


  private _eye=positionCameraToWorld [0,0,0];
  private _wanted=BR89_patrol select {!isNull _x && {!isObjectHidden _x} && {alive _x} && {_eye distance2D _x<450}};
  {
   _x params ["_truck","_parts"];
   if !(_truck in _wanted) then {{deleteVehicle _x} forEach _parts;};
  } forEach _rigs;
  _rigs=_rigs select {(_x select 0) in _wanted};
  {
   private _truck=_x;
   if (_rigs findIf {(_x select 0)==_truck}<0) then {
    private _parts=[];
    private _lights=[];
    private _housings=[];
    {
     private _side=_x;
     private _forward=if (_truck isKindOf "rhs_btr80a_vmf") then {1.65} else {if (_truck isKindOf "Van_02_base_F") then {1.1} else {if (_truck isKindOf "SUV_01_base_F") then {-0.1596} else {0.45}}};
     // Cast through the entire cab; the uppermost bounding point can be an antenna.
     private _start=_truck modelToWorldWorld [_side,_forward,6];
     private _end=_truck modelToWorldWorld [_side,_forward,-4];
     private _roof=[];
     {
      private _hits=lineIntersectsSurfaces [_start,_end,objNull,objNull,true,-1,_x,"NONE"];
      private _hit=_hits findIf {(_x select 2)==_truck || {(_x select 3)==_truck}};
      if (_hit>=0) exitWith {_roof=(_hits select _hit) select 0};
     } forEach ["FIRE","GEOM"];
     if (_roof isNotEqualTo []) then {
     private _housing=createSimpleObject ["Ca\mp_armory\misc\Red_Light\red_light_EP1.p3d",_roof,true];
     if (!isNull _housing) then {
      private _box=boundingBoxReal [_housing,0];
      _box params ["_lo","_hi"];
      private _height=(_hi select 2)-(_lo select 2);
      // Native CUP visible mesh is about 0.098 m across and 0.115 m high.
      // Simple objects can return empty LOD bounds. Never magnify this model.
      if (_height<0.05 || {_height>0.3}) then {
       _lo=[-0.049,-0.049,0.188];_hi=[0.049,0.049,0.303];_height=0.115;
      };
      private _foot=[((_lo select 0)+(_hi select 0))/2,((_lo select 1)+(_hi select 1))/2,_lo select 2];

      _housing setVectorDirAndUp [vectorDir _truck,vectorUp _truck];
      private _footWorld=_housing modelToWorldWorld _foot;
      _housing setPosWorld ((getPosWorld _housing) vectorAdd (_roof vectorDiff _footWorld));
      _housing attachTo [_truck];
      _housing setDir 0;

      _parts pushBack _housing;
      _housings pushBack _housing;
      private _lens=+_foot;
      _lens set [2,(_lo select 2)+0.72*_height];
      if ("light_lod1" in (_housing selectionNames 0)) then {_lens=_housing selectionPosition ["light_lod1",0];};
      private _light="#lightreflector" createVehicleLocal [0,0,0];
      _light setPosWorld (_housing modelToWorldWorld _lens);
      _light attachTo [_truck];
      // Attached directions are in truck space: negative X is port, positive X starboard.
      _light setVectorDirAndUp [[if (_side<0) then {-1} else {1},0,0],[0,0,1]];
      _light setLightConePars [90,65,2];
     _light setLightColor [0.015,0.12,1];
     _light setLightAmbient [0,0,0];_light setLightIntensity 0;
     _light setLightAttenuation [0,0,0,0.11111,54,96];
     _light setLightUseFlare true;_light setLightFlareSize 1.26;_light setLightFlareMaxDistance 400;
     _light setLightDayLight true;_parts pushBack _light;_lights pushBack [_light,if (_side<0) then {0} else {1}];
     };
     };
    } forEach (if (_truck isKindOf "rhs_btr80a_vmf") then {[-0.85,0.85]} else {[-0.48,0.48]});
    _rigs pushBack [_truck,_parts,_lights,-2,_housings,objNull];
   };
  } forEach _wanted;
  // The housings exist only on this client. Rebind when its player changes on respawn or remote control.
  {
   private _body=player;
   if (!isNull _body && {_body!=(_x select 5)}) then {
    {_x disableCollisionWith _body;} forEach (_x select 4);
    _x set [5,_body];
   };
  } forEach _rigs;
  _nextScan=diag_tickTime+1;
 };
 {
  _x params ["_truck","_parts","_lights","_previous"];
 private _phase=(BRP_time/1000+(_truck getVariable ["BR89_beaconOffset",0])) mod 1.2;
 private _beat=_phase mod 0.6;
 private _active=if (_beat<0.11 || {_beat>=0.19 && {_beat<0.30}}) then {floor (_phase/0.6)} else {-1};
  private _shown=if ((_truck getVariable ["C2_patrolLightsOn",false])) then {_active} else {-1};
  if (_shown!=_previous) then {
   {_x params ["_light","_side"];_light setLightIntensity (if (_side==_shown) then {1800} else {0});} forEach _lights;
   _x set [3,_shown];
  };
 } forEach _rigs;
 uiSleep (if (_rigs isEqualTo []) then {0.75} else {0.025});
};
