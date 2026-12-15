local profile = {};
gcinclude = gFunc.LoadFile('common\\gcinclude.lua');

local sets = {
    Idle = {
        Ammo = 'Staunch Tathlum +1',
        Head = 'Hashishin Kavuk +3',
        Neck = 'Warder\'s Charm +1',
        Ear1 = 'Alabaster Earring',
        Ear2 = 'Etiolation Earring',
        Body = 'Adamantite Armor',
        Hands = 'Hashi. Bazu. +3',
        Ring1 = 'Murky Ring',
        Ring2 = 'Shadow Ring',
        Back = 'Shadow Mantle',
        Waist = 'Carrier\'s Sash',
        Legs = 'Hashishin Tayt +3',
        Feet = 'Nyame Sollerets',
    },
    Resting = {
        Body = 'Hashishin Mintan +3',
        Waist = 'Fucho-no-Obi',
    },
    Idle_Regen = {
        Neck = 'Sanctity Necklace',
        --Ear1 = 'Infused Earring',
        Ring1 = 'Chirich Ring +1',
        Waist = 'Null Belt',
    },
    Idle_Refresh = {
        --Head = 'Rawhide Mask',
        Body = 'Hashishin Mintan +3',
        Ring1 = 'Stikini Ring +1',
        Ring2 = 'Stikini Ring +1',
        Waist = 'Fucho-no-Obi',
    },
    ['Town'] = {
        Ammo = 'Staunch Tathlum +1',
        Head = 'Hashishin Kavuk +3',
        Neck = 'Mirage Stole +2',
        Ear1 = 'Alabaster Earring',
        Ear2 = 'Etiolation Earring',
        Body = 'Adamantite Armor',
        Hands = 'Assim. Bazu. +4',
        Ring1 = 'Stikini Ring +1',
        Ring2 = 'Stikini Ring +1',
        Back = 'Shadow Mantle',
        Waist = 'Null Belt',
        Legs = 'Nyame Flanchard',
        Feet = 'Nyame Sollerets',
    },

    Evasion = {--worn by /kite
        Ammo = 'Staunch Tathlum +1',
        Head = 'Nyame Helm',
        Neck = 'Warder\'s Charm +1',
        Ear1 = 'Alabaster Earring',
        Ear2 = 'Eabani Earring',
        Body = 'Adamantite Armor',
        Hands = 'Nyame Gauntlets',
        Ring1 = 'Murky Ring',
        Ring2 = 'Shadow Ring',
        Back = 'Null Shawl',
        Waist = 'Null Belt',
        Legs = 'Nyame Flanchard',
        Feet = 'Nyame Sollerets',
    },

    Dt = {
        Ammo = 'Staunch Tathlum +1',
        Head = 'Nyame Helm',
        Neck = 'Warder\'s Charm +1',
        Ear1 = 'Hearty Earring',
        Ear2 = 'Eabani Earring',
        Body = 'Adamantite Armor',
        Hands = 'Nyame Gauntlets',
        Ring1 = 'Stikini Ring +1',
        Ring2 = 'Stikini Ring +1',
        Back = 'Null Shawl',
        Waist = 'Carrier\'s Sash',
        Legs = 'Nyame Flanchard',
        Feet = 'Nyame Sollerets',
    },
    SIR = {
        Ammo = 'Staunch Tathlum +1',
        Head = 'Hashishin Kavuk +3',
        Neck = 'Warder\'s Charm +1',
        Ear1 = 'Alabaster Earring',
        Ear2 = 'Etiolation Earring',
        Body = 'Adamantite Armor',
        Hands = 'Hashi. Bazu. +3',
        Ring1 = 'Murky Ring',
        Ring2 = 'Shadow Ring',
        Back = 'Shadow Mantle',
        Waist = 'Carrier\'s Sash',
        Legs = 'Hashishin Tayt +3',
        Feet = 'Nyame Sollerets',
    },

    Weapon_Tizona = {
        Main = 'Tizona',
        Sub = 'Thibron',
    },
    Weapon_Tizona_1h = {
        Main = 'Tizona',
        Sub = 'Genmei Shield',
    },
    Weapon_Caliburnus = { -- /wm cali
        Main = 'Caliburnus',
        Sub = 'Thibron',
    },
    Weapon_Caliburnus_1h = {
        Main = 'Caliburnus',
        Sub = 'Genmei Shield',
    },
    Tp_Default = {
        --sub = 'thibron',
        Ammo = 'Coiste Bodhar',
        Head = 'Malignance Chapeau',
        Neck = 'Mirage Stole +2',
        Ear1 = 'Telos Earring',
        Ear2 = 'Suppanomimi',
        Body = 'Malignance Tabard',
        Hands = 'Malignance Gloves',
        Ring1 = 'Chirich Ring +1',
        Ring2 = 'Epona\'s Ring',
        Back = 'Null Shawl',
        Waist = 'Sailfi Belt +1',
        Legs = 'Malignance Tights',
        Feet = 'Malignance Boots',
    },
    Tp_SubtleBlow = { -- /mset subtleblow: Subtle Blow pieces over Tp_Default
        Body = 'Volte Harness', -- Subtle Blow+10
    },
    Midcast = {},

    Precast = {--64
        Ammo = 'Sapience Orb',--2
        Head = 'Carmine Mask +1', --14
        Neck = 'Voltsurge Torque',--4
        Ear1 = 'Loquac. Earring', --2
        Ear2 = 'Etiolation Earring',--1
        Body = 'Pinga Tunic +1',--13
        Hands = 'Leyline Gloves',--6
        Ring1 = 'Prolix Ring',--2
        Ring2 = 'Kishar Ring',--4
        Back = { Name = 'Rosmerta\'s Cape', Augment = { [1] = '"Fast Cast"+10', [2] = 'Mag. Evasion+20', [3] = 'AGI+20', [4] = 'Evasion+45' } },
        Waist = 'Witful Belt',
        Legs = 'Pinga Pants +1',--11
        Feet = 'Carmine Greaves +1',--7
    },
    ['Blue Magic_Precast'] = {
        Ammo = 'Sapience Orb',--2
        Head = 'Carmine Mask +1',--14
        Neck = 'Voltsurge Torque',--4
        Ear1 = 'Loquac. Earring',--2
        Ear2 = 'Etiolation Earring',--1
        Body = 'Hashishin Mintan +3',
        Hands = 'Leyline Gloves',--6
        Ring1 = 'Prolix Ring',--2
        Ring2 = 'Kishar Ring',--4
        Back = { Name = 'Rosmerta\'s Cape', Augment = { [1] = '"Fast Cast"+10', [2] = 'Mag. Evasion+20', [3] = 'AGI+20', [4] = 'Evasion+45' } },
        Waist = 'Witful Belt',
        Legs = 'Pinga Pants +1',--11
        Feet = 'Carmine Greaves +1',--7
    },
    Stoneskin_Precast = {
        Ammo = 'Sapience Orb',--2
        Head = 'Carmine Mask +1',--14
        Neck = 'Voltsurge Torque',--4
        Ear1 = 'Loquac. Earring',--2
        Ear2 = 'Etiolation Earring',--1
        Body = 'Hashishin Mintan +3',
        Hands = 'Leyline Gloves',--6
        Ring1 = 'Prolix Ring',--2
        Ring2 = 'Kishar Ring',--4
        Back = { Name = 'Rosmerta\'s Cape', Augment = { [1] = '"Fast Cast"+10', [2] = 'Mag. Evasion+20', [3] = 'AGI+20', [4] = 'Evasion+45' } },
        Waist = 'Siegel Sash',
        Legs = 'Pinga Pants +1',--11
        Feet = 'Carmine Greaves +1',--7
    },

    Cure = {--I cap is 50, II cap is 30
        Ammo = 'Staunch Tathlum +1',
        --Head = 'Pinga Crown',--8
        Neck = 'Loricate Torque +1',
        Ear1 = 'Mendi. Earring',--5
        Ear2 = 'Etiolation Earring',
        Body = 'Pinga Tunic +1',--13
        Hands = 'Pinga Mittens',--16
        Ring1 = 'Metamor. Ring +1',
        Ring2 = 'Stikini Ring +1',
        Back = 'Solemnity Cape',--7
        Waist = 'Gishdubar Sash',
        Legs = 'Pinga Pants +1',--11
        Feet = 'Medium\'s Sabots',--10 atm
    },
    ['White Wind'] = {--HP+ go!
        --sub = 'sakpata\'s sword',
        Ammo = 'Egoist\'s Tathlum',
        Head = 'Nyame Helm',
        Neck = 'Unmoving Collar +1',
        Ear1 = 'Alabaster Earring',
        Ear2 = 'Tuisto Earring',
        Body = 'Pinga Tunic +1',
        Hands = 'Nyame Gauntlets',
        Ring1 = 'Gelatinous Ring +1',
        Ring2 = 'Meridian Ring',
        Back = 'Moonbeam Cape',
        Waist = 'Plat. Mog. Belt',
        Legs = 'Pinga Pants +1',
        Feet = 'Carmine Greaves +1',
    },
    BluSkill = {
        Ear1 = 'Njordr Earring',
        Ear2 = 'Hashi. Earring +1',
        Body = 'Assim. Jubbah +4',
        Back = 'Cornflower Cape',
        Legs = 'Hashishin Tayt +3',
    },
    BluMagical = {
        Ammo = 'Ghastly Tathlum',
        Head = 'Hashishin Kavuk +3',
        Neck = 'Mirage Stole +2',
        Ear1 = 'Regal Earring',
        Ear2 = 'Hashi. Earring +1',
        Body = 'Hashishin Mintan +3',
        Hands = 'Hashi. Bazu. +3',
        Ring1 = 'Metamor. Ring +1',
        Ring2 = 'Stikini Ring +1',
        Back = { Name = 'Rosmerta\'s Cape', Augment = { [1] = '"Mag. Atk. Bns."+10', [2] = 'Mag. Acc+20', [3] = 'Magic Damage+20', [4] = 'INT+30' } },
        Waist = 'Orpheus\'s Sash',
        Legs = 'Hashishin Tayt +3',
        Feet = 'Hashi. Basmak +3',
    },
    BluDark = {
        Head = 'Pixie Hairpin +1',
        Ring2 = 'Archon Ring',
    },
    BluMagicAccuracy = {
        Ammo = 'Pemphredo Tathlum',
        Head = 'Hashishin Kavuk +3',
        Neck = 'Mirage Stole +2',
        Ear1 = 'Regal Earring',
        Ear2 = 'Hashi. Earring +1',
        Body = 'Assim. Jubbah +4',
        Hands = 'Hashi. Bazu. +3',
        Ring1 = 'Stikini Ring +1',
        Ring2 = 'Stikini Ring +1',
        Back = 'Null Shawl',
        Waist = 'Null Belt',
        Legs = 'Hashishin Tayt +3',
        Feet = 'Hashi. Basmak +3',
    },
    BluStun = {
        Ammo = 'Pemphredo Tathlum',
        Head = 'Malignance Chapeau',
        Neck = 'Mirage Stole +2',
        Ear1 = 'Digni. Earring',
        Ear2 = 'Hashi. Earring +1',
        Body = 'Hashishin Mintan +3',
        Hands = 'Hashi. Bazu. +3',
        Ring1 = 'Metamor. Ring +1',
        Ring2 = 'Stikini Ring +1',
        Back = { Name = 'Rosmerta\'s Cape', Augment = { [1] = '"Mag. Atk. Bns."+10', [2] = 'Mag. Acc+20', [3] = 'Magic Damage+20', [4] = 'INT+30' } },
        Waist = 'Yamabuki-no-Obi',
        Legs = 'Hashishin Tayt +3',
        Feet = 'Hashi. Basmak +3',
    },
    BluPhysical = {
        Ammo = 'Coiste Bodhar',
        Head = 'Nyame Helm',
        Neck = 'Mirage Stole +2',
        Ear1 = 'Regal Earring',
        Ear2 = 'Hashi. Earring +1',
        Body = 'Malignance Tabard',
        Hands = 'Nyame Gauntlets',
        Ring1 = 'Petrov Ring',
        Ring2 = 'Ephramad\'s Ring',
        Back = { Name = 'Rosmerta\'s Cape', Augment = { [1] = 'STR+30', [2] = 'Accuracy+20', [3] = 'Attack+20', [4] = 'Weapon skill damage +10%', [5] = 'Phys. dmg. taken -10%' } },
        Waist = 'Prosilio Belt +1',
        Legs = 'Jhakri Slops +2',
        Feet = 'Gleti\'s Boots',
    },
    CMP = {
        Ammo = 'Pemphredo Tathlum',
        --Head = 'Ipoca Beret',--in storage probably
        Neck = 'Incanter\'s Torque',
        Ear1 = 'Mendi. Earring',
        Ring1 = 'Metamor. Ring +1',
        Ring2 = 'Kishar Ring',
        Back = 'Solemnity Cape',
        Waist = 'Hachirin-no-Obi',
        --Legs = 'Augury Cuisses +1',--in storage probably
        Feet = 'Amalric Nails +1',
    },

    Preshot = {
        Range = 'Aliyat Chakram',
        Ammo = 'displaced',
    },
    Midshot = {
        Range = 'Aliyat Chakram',
        Ammo = 'displaced',
        Ear1 = 'Telos Earring',
        Ear2 = 'Crep. Earring',
    },

    Ws_Default = {
        Ammo = 'Coiste Bodhar',
        Head = 'Hashishin Kavuk +3',
        Neck = 'Fotia Gorget',
        Ear2 = 'Telos Earring',
        Ear1 = 'Digni. Earring',
        Body = 'Assim. Jubbah +4',
        Hands = 'Nyame Gauntlets',
        Ring1 = 'Petrov Ring',
        Ring2 = 'Ephramad\'s Ring',
        Back = { Name = 'Rosmerta\'s Cape', Augment = { [1] = 'Phys. dmg. taken -10%', [2] = 'STR+30', [3] = 'Accuracy+20', [4] = 'Attack+20', [5] = 'Weapon skill damage +10%' } },
        Waist = 'Fotia Belt',
        Legs = 'Nyame Flanchard',
        Feet = 'Nyame Sollerets',
    },
    ['Chant du Cygne'] = {
        Ammo = 'Jukukik Feather',
        Head = 'Adhemar Bonnet +1',
        Neck = 'Mirage Stole +2',
        Ear2 = 'Telos Earring',
        Ear1 = 'Digni. Earring',
        Body = 'Gleti\'s Cuirass',
        Hands = 'Adhemar Wrist. +1',
        Ring1 = 'Begrudging Ring',
        Ring2 = 'Epona\'s Ring',
        Back = { Name = 'Rosmerta\'s Cape', Augment = { [1] = '"Dbl.Atk."+10', [2] = 'Phys. dmg. taken -10%', [3] = 'Accuracy+20', [4] = 'Attack+20', [5] = 'DEX+30' } },
        Legs = 'Gleti\'s Breeches',
        Feet = 'Gleti\'s Boots',
    },
    ['Savage Blade'] = {
        Ammo = 'Coiste Bodhar',
        Head = 'Hashishin Kavuk +3',
        Neck = 'Mirage Stole +2',
        Ear2 = 'Alabaster Earring',
        Body = 'Assim. Jubbah +4',
        Hands = 'Nyame Gauntlets',
        Ring1 = 'Petrov Ring',
        Ring2 = 'Ephramad\'s Ring',
        Back = { Name = 'Rosmerta\'s Cape', Augment = { [1] = 'Phys. dmg. taken -10%', [2] = 'STR+30', [3] = 'Accuracy+20', [4] = 'Attack+20', [5] = 'Weapon skill damage +10%' } },
        Waist = 'Sailfi Belt +1',
        Legs = 'Nyame Flanchard',
        Feet = 'Nyame Sollerets',
    },
    Imperator = {
        Ammo = 'Coiste Bodhar',
        Head = 'Hashishin Kavuk +3',
        Neck = 'Mirage Stole +2',
        Ear2 = 'Alabaster Earring',
        Body = 'Nyame Mail',
        Hands = 'Nyame Gauntlets',
        Ring1 = 'Petrov Ring',
        Ring2 = 'Ephramad\'s Ring',
        Back = { Name = 'Rosmerta\'s Cape', Augment = { [1] = 'Phys. dmg. taken -10%', [2] = 'STR+30', [3] = 'Accuracy+20', [4] = 'Attack+20', [5] = 'Weapon skill damage +10%' } },
        Waist = 'Kentarch Belt +1',
        Legs = 'Nyame Flanchard',
        Feet = 'Nyame Sollerets',
    },
    Expiacion = {
        Ammo = 'Crepuscular Pebble',
        Head = 'Hashishin Kavuk +3',
        Neck = 'Mirage Stole +2',
        Ear2 = 'Alabaster Earring',
        Body = 'Assim. Jubbah +4',
        Hands = 'Gleti\'s Gauntlets',
        Ring1 = 'Sroda Ring',
        Ring2 = 'Ephramad\'s Ring',
        Back = { Name = 'Rosmerta\'s Cape', Augment = { [1] = 'Phys. dmg. taken -10%', [2] = 'STR+30', [3] = 'Accuracy+20', [4] = 'Attack+20', [5] = 'Weapon skill damage +10%' } },
        Waist = 'Sailfi Belt +1',
        Legs = 'Nyame Flanchard',
        Feet = 'Nyame Sollerets',
    },
    Requiescat = {
        Head = 'Hashishin Kavuk +3',
        Neck = 'Fotia Gorget',
        Ear2 = 'Brutal Earring',
        Body = 'Hashishin Mintan +3',
        Hands = 'Nyame Gauntlets',
        --Ring1 = 'archon ring',
        Ring1 = 'Metamor. Ring +1',
        Waist = 'Fotia Belt',
        Legs = 'Gleti\'s Breeches',
        Feet = 'Jhakri Pigaches +2',
    },
    ['Sanguine Blade'] = {
        Ammo = 'Ghastly Tathlum',
        Head = 'Hashishin Kavuk +3',
        Neck = 'Sibyl Scarf',
        Ear2 = 'Regal Earring',
        Ear1 = 'Malignance Earring',
        Body = 'Nyame Mail',
        Hands = 'Jhakri Cuffs +2',
        Ring1 = 'Metamor. Ring +1',
        Ring2 = 'Archon Ring',
        Back = { Name = 'Rosmerta\'s Cape', Augment = { [1] = '"Mag. Atk. Bns."+10', [2] = 'Mag. Acc+20', [3] = 'Magic Damage+20', [4] = 'INT+30' } },
        Waist = 'Orpheus\'s Sash',
        Legs = 'Nyame Flanchard',
        Feet = 'Hashi. Basmak +3',
    },
    Ca = {
        Head = 'Hashishin Kavuk +3',
        Feet = 'Hashi. Basmak +3',
        --Feet = 'Assim. Charuqs +1',
    },
    Ba = {
        Feet = 'Hashi. Basmak +3',
    },
    Diffusion = {
        Feet = 'Luhlaza Charuqs',
    },
    Efflux = {
        Legs = 'Hashishin Tayt +3',
    },

    Enmity = {
        Neck = 'Unmoving Collar +1',
        Ear2 = 'Cryptic Earring',
        Ring1 = 'Eihwaz Ring',
    },

    TH = {
        Head = { Name = 'Herculean Helm', Augment = { [1] = 'Accuracy+30', [2] = 'Attack+18', [3] = '"Fast Cast"+3', [4] = '"Treasure Hunter"+2' } },
        Waist = 'Chaac Belt',
    },
    Salvage = {
        Main = 'Tizona',
        Sub = 'Bunzi\'s Rod',
    },
    Movement = {
        Ring1 = 'Shneddick Ring',
    },
    XIRoll = { -- worn standing idle with a roll at 11
        Ring2 = 'Roller\'s Ring',
    },
    -- Templates: fill the ones you use; an empty set changes nothing.
    Buffs = { -- while the buff is up: idle and engaged
        ['Aftermath: Lv.3'] = {},
    },
    Buffs_Ws = { -- while the buff is up: weapon skills
        ['Aftermath: Lv.3'] = {},
    },
};
profile.Sets = sets;
-- Kept for this job by Get gear (/meeb gear), with every set's gear: gear into your Wardrobes, supplies into Inventory up to the count; /meeb edit Settings edits it.
profile.Packer = {
    { Name = 'Echo Drops', Quantity = 12 },
    { Name = 'Grape Daifuku', Quantity = 12 },
    { Name = 'Grape Daifuku +1', Quantity = 12 },
    { Name = 'Holy Water', Quantity = 12 },
    { Name = 'Panacea', Quantity = 12 },
    { Name = 'Remedy', Quantity = 12 },
};

local ByName, Family = gcinclude.ByName, gcinclude.Family;

profile.OnLoad = function()
    gSettings.AllowAddSet = true;
    gcinclude.AlwaysDualWield = true;
    gcinclude.WeaponModes = {'None', 'Tizona', 'Caliburnus'};
    gcinclude.DefaultWeapons = 'Tizona';
    gcinclude.SubModes = {'None', 'Bunzi\'s Rod'}; -- /subw bunzi: nuke offhand (Tizona stays), /subw none: back to the mode's Thibron. A Sub swap resets TP
    -- Rules (/meeb edit, RULES): when this, wear that, as data. A rule with at = goes on where gcinclude.RulesAt(...) is in the handlers below.
    gcinclude.Rules = {
        { on = 'Default', at = 'Default 1', when = { toggle = { dt = true } }, wear = 'Dt' },
        { on = 'Default', at = 'Default 1', when = { toggle = { kite = true } }, wear = 'Evasion', exact = true },
        { on = 'Ability', at = 'Ability 1', when = { name = 'Provoke' }, wear = 'Enmity', exact = true },
        { on = 'Midcast', at = 'Midcast 1', when = { buff = 'Chain Affinity' }, wear = 'Ca', exact = true },
        { on = 'Midcast', at = 'Midcast 1', when = { buff = 'Burst Affinity' }, wear = 'Ba', exact = true },
        { on = 'Midcast', at = 'Midcast 1', when = { buff = 'Efflux' }, wear = 'Efflux', exact = true },
        { on = 'Midcast', at = 'Midcast 1', when = { buff = 'Diffusion' }, wear = 'Diffusion', exact = true },
        { on = 'Default', when = { zone = { has = 'Remnants' } }, wear = 'Salvage', exact = true, note = 'lazy equip weapons for salvage runs' },
        { on = 'Midcast', at = 'Midcast 2', when = { inlist = 'BluMagPhysical', skill = 'Blue Magic' }, wear = 'BluPhysical', exact = true },
        { on = 'Midcast', at = 'Midcast 2', when = { inlist = { isnt = 'BluMagPhysical' }, skill = 'Blue Magic' }, wear = 'BluMagical', exact = true },
        { on = 'Midcast', at = 'Midcast 2', first = {
            { when = { inlist = 'BluMagDebuff' }, wear = 'BluMagicAccuracy', exact = true },
            { when = { inlist = 'BluMagStun' }, wear = 'BluStun', exact = true },
            { when = { inlist = 'BluMagBuff' }, wear = 'CMP', exact = true },
            { when = { inlist = 'BluMagSkill' }, wear = 'BluSkill', exact = true },
            { when = { inlist = 'BluMagCure' }, wear = 'Cure', exact = true },
            { when = { inlist = 'BluMagEnmity' }, wear = 'Enmity', exact = true },
            { when = { any = { { name = { pattern = 'Evryone. Grudge' } }, { name = { has = 'Tenebral Crush' } } } }, wear = 'BluDark', exact = true },
        } },
    };
    gcinclude.Initialize();

end

profile.OnUnload = function()
    gcinclude.Unload();
end

profile.HandleCommand = function(args)
    gcinclude.HandleCommands(args);
end

profile.HandleDefault = function()
    gcinclude.EquipIdle(); -- Idle, then Idle_<mode> (/idleset)

    local player = gData.GetPlayer();
    if (player.Status == 'Engaged') then
        gcinclude.EquipMode('Tp');
    elseif (player.Status == 'Resting') then
        gFunc.EquipSet(sets.Resting);
    elseif (player.IsMoving == true) then
        gFunc.EquipSet(sets.Movement);
    end

    -- job layers go before CheckDefault so engine layers (weapons, mdt/Aminon, Hoxne, TH, received, buffs, XIRoll) sit on top
    gcinclude.RulesAt('Default 1');
    gcinclude.CheckDefault ();
end

profile.HandleAbility = function()
    local ability = gData.GetAction();
    gcinclude.RulesAt('Ability 1');
    ByName(ability.Name); -- a set named after the ability, e.g. ['Azure Lore']
    gcinclude.CheckCancels();
end

profile.HandlePrecast = function()
    local spell = gData.GetAction();
    gFunc.EquipSet(sets.Precast);
    ByName(spell.Skill .. '_Precast'); -- e.g. ['Healing Magic_Precast']
    ByName(Family(spell.Name) .. '_Precast'); -- e.g. ['Stoneskin_Precast'], on top
    gcinclude.CheckCancels();
end

profile.HandleMidcast = function()
    local spell = gData.GetAction();

    gFunc.EquipSet(sets.Midcast);
    gcinclude.RulesAt('Midcast 2');
    ByName(spell.Name); -- a set named after the spell, e.g. ['White Wind']

    gcinclude.RulesAt('Midcast 1');

    if gcinclude.BluMagTH:contains(spell.Name) then gcinclude.CheckTH(true) end -- AoE: tags the adds too
end

profile.HandlePreshot = function()
    gFunc.EquipSet(sets.Preshot);
end

profile.HandleMidshot = function()
    gFunc.EquipSet(sets.Midshot);

    gcinclude.CheckTH();
end

profile.HandleWeaponskill = function()
    if (gcinclude.CheckWsBailout() == false) then gFunc.CancelAction(); return end
    local ws = gData.GetAction();
    gcinclude.EquipMode('Ws');
    ByName(ws.Name); -- e.g. ['Expiacion'], then ['Expiacion_<mset>']
end

return profile;
