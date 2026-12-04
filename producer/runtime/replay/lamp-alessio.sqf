if (!hasInterface) exitWith {};
// Tune the two active long-beam reflectors after the addon resolves power and damage.
if (isClass (configFile >> "CfgPatches" >> "C2_Alessio_Compat")) then {
 [] spawn {
  waitUntil {uiSleep 0.1; !isNil "C2A_fnc_updateBeams"};
  if (!isNil "C2_originalAlessioBeamUpdate") exitWith {};
  C2_renderedLongBeams=[];
  C2_policeRenderedBeams=[];
  C2_fnc_placePoliceRenderedBeam={
   params ["_lamp","_car","_offset"];
   // attachTo resolves against simulation pose. Express the rendered mount in that frame.
   private _pos=_car modelToWorldVisualWorld _offset;
   private _mount=_car vectorWorldToModel (_pos vectorDiff (_car modelToWorldWorld [0,0,0]));
   private _dir=_car vectorWorldToModel vectorDirVisual _car;
   private _up=_car vectorWorldToModel vectorUpVisual _car;
   _lamp attachTo [_car,_mount];
   _lamp setVectorDirAndUp [_dir,_up];
  };
  addMissionEventHandler ["Draw3D",{
   for "_i" from ((count C2_policeRenderedBeams)-1) to 0 step -1 do {
    private _entry=C2_policeRenderedBeams select _i;
    _entry params ["_lamp","_car"];
    if (isNull _lamp || {isNull _car}) then {
     if (!isNull _lamp) then {_lamp setLightIntensity 0;};
     C2_policeRenderedBeams deleteAt _i;
    } else {_entry call C2_fnc_placePoliceRenderedBeam;};
   };
  }];
  C2_fnc_placeRenderedBeam={
 params ["_lamp","_car","_offset"];
 private _axis=_lamp getVariable ["C2_modelBeamAxis",[]];
 if (_axis isEqualTo []) then {
  private _name=_lamp getVariable ["C2_beamMountName",_lamp getVariable ["C2_liveBeamMount",""]];
  private _configs=configOf _car >> "Reflectors";
  {
   private _cfg=_configs >> _x;
   if (getText (_cfg >> "position")==_name) exitWith {
    private _end=_car selectionPosition [getText (_cfg >> "direction"),"Memory"];
    _axis=vectorNormalized (_end vectorDiff _offset);
   };
  } forEach ["LightCarHeadL01","LightCarHeadR01"];
  if (_axis isEqualTo [] || {vectorMagnitude _axis<0.9}) then {_axis=[0,1,0];};
  _lamp setVariable ["C2_modelBeamAxis",_axis];
 };
 private _pos=_car modelToWorldVisualWorld _offset;
 private _dir=vectorNormalized (_car vectorModelToWorldVisual _axis);
 private _right=vectorNormalized (_dir vectorCrossProduct (vectorUpVisual _car));
 private _up=vectorNormalized (_right vectorCrossProduct _dir);
 private _vel=velocity _car;
 _lamp setVelocityTransformation [_pos,_pos,_vel,_vel,_dir,_dir,_up,_up,1,[0,0,0]];
};
  addMissionEventHandler ["EachFrame",{
   for "_i" from ((count C2_renderedLongBeams)-1) to 0 step -1 do {
    private _entry=C2_renderedLongBeams select _i;
    _entry params ["_lamp","_car"];
    if (isNull _lamp || {isNull _car}) then {
     if (!isNull _lamp) then {_lamp setLightIntensity 0;};
     C2_renderedLongBeams deleteAt _i;
    } else {
     _entry call C2_fnc_placeRenderedBeam;
    };
   };
  }];
  C2_originalAlessioBeamUpdate=C2A_fnc_updateBeams;
  C2A_fnc_updateBeams={
   params ["_car","_lights"];
   _this call C2_originalAlessioBeamUpdate;
   // Police variants have the addon's emergency lightbar action.
   if (isClass (configOf _car >> "UserActions" >> "gyropharef")) exitWith {
    // #lightreflector is a #local object and cannot retain setVariable state.
    // Keep this viewer's lamp state on the vehicle, never broadcast it.
    private _states=_car getVariable ["C2_policeBeamStates",[]];
    _states=_states select {private _lamp=_x select 0;_lights findIf {(_x select 0)==_lamp}>=0};
    _car setVariable ["C2_policeBeamStates",_states];
    {
     _x params ["_lamp","_hit","_selection","_lit","_short","_longLamp","_mode"];
     if (!isNull _lamp) then {
      private _idx=_states findIf {(_x select 0)==_lamp};
      if (_idx<0) then {_idx=_states pushBack [_lamp,[],-1,false];};
      private _state=_states select _idx;
      private _mount=_state select 1;
      if (_mount isEqualTo []) then {
       private _mounts=_car getVariable ["C2_policeHeadlightMounts",[]];
       if (_mounts isEqualTo []) then {
        {
         private _cfg=configOf _car >> "Reflectors" >> _x;
         private _pos=_car selectionPosition [getText (_cfg >> "position"),"Memory"];
         private _aim=_car selectionPosition [getText (_cfg >> "direction"),"Memory"];
         if (_pos distance _aim>0.01) then {_mounts pushBack [_pos,getNumber (_cfg >> "intensity")];};
        } forEach ["LightCarHeadL01","LightCarHeadL02","LightCarHeadR01","LightCarHeadR02"];
        _car setVariable ["C2_policeHeadlightMounts",_mounts];
       };
       if (count _mounts==count _lights) then {
        _mount=_mounts select _forEachIndex;
        _lamp attachTo [_car,_mount select 0];
        _state set [1,_mount];
       };
      };
      if (_mount isNotEqualTo []) then {
       // Attached lights use chassis-local axes. Never transform the heading a second time.
       if (_mode!=(_state select 2)) then {
        _lamp setVectorDirAndUp [[0,1,0],[0,0,1]];
        if (_mode==1) then {
         _lamp setLightAttenuation [0,0,0,0.01,100,250];
         _lamp setLightConePars [30,21,1];_lamp setLightColor [0.80,0.90,1];
        };
        _state set [2,_mode];
       };
       private _follow=_mode==1 && {_lit} && {_longLamp};
       if (_follow!=(_state select 3)) then {
        if (_follow) then {
         C2_policeRenderedBeams pushBack [_lamp,_car,_mount select 0];
        } else {
         private _idx=C2_policeRenderedBeams findIf {(_x select 0)==_lamp};
         if (_idx>=0) then {C2_policeRenderedBeams deleteAt _idx;};
         _lamp attachTo [_car,_mount select 0];
         _lamp setVectorDirAndUp [[0,1,0],[0,0,1]];
        };
        _state set [3,_follow];
       };
       if (_follow) then {_lamp setLightIntensity 30000;};
       if (_mode==0 && {(_mount select 1)>0}) then {_lamp setLightIntensity 0;};
      };
     };
    } forEach _lights;
   };
   {
    private _lamp=_x select 0;
    private _active=(_x select 6)==1 && {_x select 5} && {_x select 3};
    if (_active != (_lamp getVariable ["C2_longBeamTuned",false])) then {
     if (_active) then {
      // Match the addon's reflector order, including its missing-memory-point filter.
      private _mounts=_car getVariable ["C2_beamMounts",[]];
      if (_mounts isEqualTo []) then {
       {
        private _cfg=configOf _car >> "Reflectors" >> _x;
        private _name=getText (_cfg >> "position");
        private _pos=_car selectionPosition [_name,"Memory"];
        private _end=_car selectionPosition [getText (_cfg >> "direction"),"Memory"];
        if (_pos distance _end>0.01) then {_mounts pushBack [_name,_pos];};
       } forEach ["LightCarHeadL01","LightCarHeadL02","LightCarHeadR01","LightCarHeadR02"];
       _car setVariable ["C2_beamMounts",_mounts];
      };
      if (count _mounts==count _lights) then {
       private _mount=_mounts select _forEachIndex;
       private _entry=[_lamp,_car,_mount select 1];
       _lamp setVariable ["C2_beamMountName",_mount select 0];
       detach _lamp;
       _entry call C2_fnc_placeRenderedBeam;
       C2_renderedLongBeams pushBack _entry;
      };
      _lamp setLightIntensity 30000;
      _lamp setLightAttenuation [0,0,0,0.01,100,250];
      _lamp setLightConePars [30,21,1];
      _lamp setLightColor [0.80,0.90,1];
     } else {
      private _idx=C2_renderedLongBeams findIf {(_x select 0)==_lamp};
      if (_idx>=0) then {
       C2_renderedLongBeams deleteAt _idx;
       _lamp attachTo [_car,[0,0,0],_lamp getVariable "C2_beamMountName"];
       private _axes=if ((_x select 6)==1) then {[[0,1,0],[0,0,1]]} else {(_x select 4) select 6};
       _lamp setVectorDirAndUp _axes;
      };
     };
     _lamp setVariable ["C2_longBeamTuned",_active];
    };
   } forEach (_this select 1);
  };
 };
};
