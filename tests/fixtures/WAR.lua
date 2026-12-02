-- A small WAR job file for the engine tests: the examples' layout (examples/WAR.lua), few sets, test gear.
local profile = {};
gcinclude = gFunc.LoadFile('common\\gcinclude.lua');

local sets = {
    Idle = { Head = 'Idle Hat' },
    Idle_Regain = { Main = 'Regain Club' }, -- /idleset Regain
    Idle_Refresh = { Sub = 'Idle Shield' }, -- /idleset Refresh: a Sub alone
    Weapon_Naegling = { Main = 'Naegling', Sub = 'Thibron' },
    Weapon_Naegling_1h = { Main = 'Naegling', Sub = 'Blurred Shield +1' },
    Tp_Default = { Head = 'Tp Hat' },
    Ws_Default = { Head = 'Ws Hat' },
    Precast = { Head = 'Fast Hat' },
    Midcast = {},
    ['Elemental Magic'] = { Main = 'Nuke Staff', Sub = 'Staff Grip' },
    Impact = { Body = 'Twilight Cloak' },
    Preshot = {},
    Midshot = {},
    Resting = {},
    Movement = {},
};
profile.Sets = sets;
profile.Packer = {};

local ByName, Family = gcinclude.ByName, gcinclude.Family;

profile.OnLoad = function()
    gcinclude.WeaponModes = {'Naegling'};
    gcinclude.DefaultWeapons = 'Naegling';
    gcinclude.Initialize();
end

profile.OnUnload = function() gcinclude.Unload(); end
profile.HandleCommand = function(args) gcinclude.HandleCommands(args); end

profile.HandleDefault = function()
    local player = gData.GetPlayer();
    gcinclude.EquipIdle();
    if (player.Status == 'Engaged') then
        gcinclude.EquipMode('Tp');
    elseif (player.Status == 'Resting') then
        gFunc.EquipSet(sets.Resting);
    elseif (player.IsMoving == true) then
        gFunc.EquipSet(sets.Movement);
    end
    gcinclude.CheckDefault();
end

profile.HandleAbility = function()
    ByName(gData.GetAction().Name);
    gcinclude.CheckCancels();
end

profile.HandlePrecast = function()
    gFunc.EquipSet(sets.Precast);
    gcinclude.CheckCancels();
end

profile.HandleMidcast = function()
    local spell = gData.GetAction();
    gFunc.EquipSet(sets.Midcast);
    ByName(spell.Skill);
    if not ByName(spell.Name) then ByName(Family(spell.Name)) end
    gcinclude.CheckTH();
end

profile.HandlePreshot = function() gFunc.EquipSet(sets.Preshot); end
profile.HandleMidshot = function() gFunc.EquipSet(sets.Midshot); gcinclude.CheckTH(); end

profile.HandleWeaponskill = function()
    if (gcinclude.CheckWsBailout() == false) then gFunc.CancelAction(); return end
    gcinclude.EquipMode('Ws');
    ByName(gData.GetAction().Name);
end

return profile;
