local profile = {};
gcinclude = gFunc.LoadFile('common\\gcinclude.lua');
gcinclude.settings.WeaponTPGuard = 0; -- songs and JAs always get their weapons: worth the TP

local sets = {
    ['Idle'] = {
        Main = 'Carnwenhan',
        Sub = 'Ammurapi Shield',
        Range = 'Loughnashade',
        Head = 'Fili Calot +3',
        Neck = 'Warder\'s Charm +1',
        Ear1 = 'Hearty Earring',
        Ear2 = 'Alabaster Earring',
        Body = 'Adamantite Armor',
        Hands = 'Nyame Gauntlets',
        Ring1 = 'Murky Ring',
        Ring2 = 'Shadow Ring',
        Back = 'Shadow Mantle',
        Waist = 'Carrier\'s Sash',
        Legs = 'Fili Rhingrave +3',
        Feet = 'Nyame Sollerets',
    },
    Resting = {},
    Idle_Regen = {
        Neck = 'Null Loop',
        Ear1 = 'Infused Earring',
        Ring1 = 'Chirich Ring +1',
    },
    Town = {
        Main = 'Carnwenhan',
        Sub = 'Ammurapi Shield',
        Range = 'Loughnashade',
        Head = 'Nyame Helm',
        Neck = 'Warder\'s Charm +1',
        Body = 'Adamantite Armor',
        Hands = 'Brioso Cuffs +4',
        Back = 'Shadow Mantle',
        Legs = 'Revelation Brais',
        Feet = 'Revelation Sab.',
    },

    Dt = {
        Head = 'Fili Calot +3',
        Neck = 'Warder\'s Charm +1',
        Ear1 = 'Eabani Earring',
        Ear2 = 'Alabaster Earring',
        Body = 'Adamantite Armor',
        Hands = 'Nyame Gauntlets',
        Ring1 = 'Fortified Ring',
        Ring2 = 'Shadow Ring',
        Back = 'Shadow Mantle',
        Waist = 'Carrier\'s Sash',
        Legs = 'Nyame Flanchard',
        Feet = 'Nyame Sollerets',
    },
    Aminon = { -- /aminon locks these; no Range/Ammo here, so instruments still swap for songs
        Main = 'Carnwenhan',
        Sub = 'Ammurapi Shield',
    },
    SIR = {
        Head = 'Fili Calot +3',
        Neck = 'Warder\'s Charm +1',
        Ear1 = 'Hearty Earring',
        Ear2 = 'Alabaster Earring',
        Body = 'Adamantite Armor',
        Hands = 'Nyame Gauntlets',
        Ring1 = 'Murky Ring',
        Ring2 = 'Shadow Ring',
        Back = 'Shadow Mantle',
        Waist = 'Carrier\'s Sash',
        Legs = 'Fili Rhingrave +3',
        Feet = 'Nyame Sollerets',
    },

    Weapon_Carnwenhan = {
        Main = 'Carnwenhan',
        Sub = 'Fusetto +2',
    },
    Weapon_Carnwenhan_1h = {
        Main = 'Carnwenhan',
        Sub = 'Genmei Shield',
    },
    Weapon_CarnwenhanAcc = {
        Main = 'Carnwenhan',
        Sub = 'Gleti\'s Knife',
    },
    Weapon_CarnwenhanAcc_1h = {
        Main = 'Carnwenhan',
        Sub = 'Genmei Shield',
    },
    Weapon_Naegling = {
        Main = 'Naegling',
        Sub = 'Fusetto +2',
    },
    Weapon_Naegling_1h = {
        Main = 'Naegling',
        Sub = 'Genmei Shield',
    },
    Tp_Default = {
        Main = 'Naegling',
        Sub = 'Fusetto +2',
        Range = { Name = 'Linos', Augment = { [1] = 'Accuracy+13', [2] = '"Store TP"+4', [3] = 'Attack+13', [4] = 'Quadruple Attack +3' } },
        Head = 'Perfection Masque',
        Neck = 'Bard\'s Charm +2',
        Ear1 = 'Eabani Earring',
        Ear2 = 'Telos Earring',
        Body = 'Perfection Plate.',
        Hands = 'Bunzi\'s Gloves',
        Ring1 = 'Chirich Ring +1',
        Ring2 = 'Moonlight Ring',
        Back = 'Null Shawl',
        Waist = 'Reiki Yotai',
        Legs = 'Revelation Brais',
        Feet = 'Revelation Sab.',
    },
    Midcast = {},

    Precast = { --74
        Main = 'Carnwenhan',
        Sub = 'Kali',
        Range = 'Loughnashade',
        Head = 'Bunzi\'s Hat', --10
        Neck = 'Voltsurge Torque',
        Ear1 = 'Loquac. Earring',
        Ear2 = 'Etiolation Earring', --2
        Body = 'Inyanga Jubbah +2', --14
        Hands = 'Leyline Gloves', --6
        Ring1 = 'Weather. Ring',
        Ring2 = 'Kishar Ring', --5
        Back = 'Fi Follet Cape +1',
        Waist = 'Witful Belt', --3
        Legs = 'Volte Brais',
        Feet = 'Fili Cothurnes +3',
    },
    ['Healing Magic_Precast'] = {
        Ear2 = 'Mendi. Earring',
        Feet = 'Vanya Clogs',
    },
    ['Enhancing Magic_Precast'] = {
        Waist = 'Siegel Sash',
    },
    Stoneskin_Precast = {
        Head = 'Umuthi Hat',
        Neck = 'Stone Gorget',
        Waist = 'Siegel Sash',
        Legs = 'Haven Hose',
    },
    Singing_Precast = { --87. Main/Sub: not on Lullaby (SongWeapons keeps yours), nor on enemy songs with /songlock
        Main = 'Carnwenhan',
        Sub = 'Kali',
        Range = 'Loughnashade',
        Head = 'Fili Calot +3', --14
        Neck = 'Voltsurge Torque',
        Ear1 = 'Loquac. Earring',
        Ear2 = 'Etiolation Earring',
        Body = 'Inyanga Jubbah +2', --14
        Hands = 'Gende. Gages +1', --6
        Ring1 = 'Weather. Ring',
        Ring2 = 'Kishar Ring', --5
        Back = 'Fi Follet Cape +1',
        Waist = 'Witful Belt', --3
        Legs = 'Kaykaus Tights +1', --6
        Feet = 'Fili Cothurnes +3',
    },

    ['Honor March_Precast'] = { --87
        Main = 'Carnwenhan',
        Sub = 'Kali',
        Range = 'Marsyas',
        Head = 'Fili Calot +3', --14
        Neck = 'Voltsurge Torque',
        Ear1 = 'Loquac. Earring',
        Ear2 = 'Etiolation Earring',
        Body = 'Inyanga Jubbah +2', --14
        Hands = 'Gende. Gages +1', --7
        Ring1 = 'Weather. Ring',
        Ring2 = 'Kishar Ring', --5
        Back = 'Fi Follet Cape +1',
        Waist = 'Witful Belt', --3
        Legs = 'Kaykaus Tights +1', --7
        Feet = 'Fili Cothurnes +3',
    },

    ['Aria of Passion_Precast'] = { --87
        Main = 'Carnwenhan',
        Sub = 'Kali',
        Range = 'Loughnashade',
        Head = 'Fili Calot +3', --14
        Neck = 'Voltsurge Torque',--4
        Ear1 = 'Loquac. Earring', --2
        Ear2 = 'Etiolation Earring', --2
        Body = 'Inyanga Jubbah +2', --14
        Hands = 'Gende. Gages +1', --7
        Ring1 = 'Weather. Ring',--2
        Ring2 = 'Kishar Ring', --5
        Back = 'Fi Follet Cape +1',
        Waist = 'Witful Belt', --3
        Legs = 'Kaykaus Tights +1', --7
        Feet = 'Fili Cothurnes +3',--13
    },

    ['Healing Magic'] = {--I cap is 50, II cap is 30
       --Main = 'Bunzi\'s Rod',--I 30
        Sub = 'Ammurapi Shield',
        Ammo = 'Pemphredo Tathlum',
        Neck = 'Nodens Gorget',--I 5
        Ear1 = 'Regal Earring',
        Ear2 = 'Mendi. Earring',--I 5
        Hands = 'Nyame Gauntlets',
        Ring1 = 'Stikini Ring +1',
        Ring2 = 'Metamor. Ring +1',
        Back = 'Solemnity Cape',
        Waist = 'Rumination Sash',
        Legs = 'Kaykaus Tights +1', --7
        Feet = 'Vanya Clogs',--I 10
    },
    Self_Cure = {--cap 30
        Waist = 'Gishdubar Sash',
    },
    Regen = {
        Main = 'Bolelabunga',
        Sub = 'Ammurapi Shield',
        Body = 'Telchine Chas.',
        Waist = 'Embla Sash',
        Legs = 'Telchine Braconi',
        Feet = 'Telchine Pigaches',
    },
    Cursna = {
        Ring1 = 'Purity Ring',
        Waist = 'Gishdubar Sash',
        Feet = 'Vanya Clogs',
    },

    ['Enhancing Magic'] = {
        Head = 'Befouled Crown',
        Neck = 'Incanter\'s Torque',
        Ear1 = 'Andoaa Earring',
        Ear2 = 'Mendi. Earring',
        Body = 'Telchine Chas.',
        Hands = 'Nyame Gauntlets',
        Ring1 = 'Murky Ring',
        Ring2 = 'Metamor. Ring +1',
        Back = 'Solemnity Cape',
        Waist = 'Witful Belt',
        Legs = 'Telchine Braconi',
        Feet = 'Telchine Pigaches',
    },
    Stoneskin = {
        Neck = 'Nodens Gorget',
        Waist = 'Siegel Sash',
    },
    Refresh = {
        Waist = 'Gishdubar Sash',
    },

    ['Enfeebling Magic'] = { --abs-tp
        Sub = 'Ammurapi Shield',
        Head = 'Bunzi\'s Hat',
        Neck = 'Voltsurge Torque',
        Ear1 = 'Regal Earring',
        Ear2 = 'Alabaster Earring',
        Body = 'Inyanga Jubbah +2',
        Hands = 'Leyline Gloves',
        Ring1 = 'Weather. Ring',
        Ring2 = 'Stikini Ring +1',
        Back = 'Null Shawl',
        Waist = 'Null Belt',
        Legs = 'Volte Brais',
        Feet = 'Fili Cothurnes +3',
    },

    Wind = { -- enemy songs. Main/Sub: not on Lullaby (SongWeapons keeps yours), nor on any enemy song with /songlock
        Main = 'Carnwenhan',
        Sub = 'Ammurapi Shield',
        Range = 'Loughnashade',
        Head = 'Brioso Roundlet +2',
        Neck = 'Mnbw. Whistle +1',
        Ear1 = 'Loquac. Earring',
        Ear2 = 'Etiolation Earring',
        Body = 'Fili Hongreline +3',
        Hands = 'Brioso Cuffs +2',
        Ring1 = 'Stikini Ring +1',
        Ring2 = 'Kishar Ring',
        Back = 'Fi Follet Cape +1',
        Waist = 'Witful Belt',
        Legs = 'Fili Rhingrave +3',
        Feet = 'Brioso Slippers +4',
    },
    Aria = {
        Main = 'Carnwenhan',
        Sub = 'Kali',
        Range = 'Loughnashade',
        Head = 'Fili Calot +3',
        Neck = 'Mnbw. Whistle +1',
        Ear1 = 'Loquac. Earring',
        Ear2 = 'Etiolation Earring',
        Body = 'Fili Hongreline +3',
        Hands = 'Fili Manchettes +3',
        Ring1 = 'Stikini Ring +1',
        Ring2 = 'Kishar Ring',
        Back = 'Fi Follet Cape +1',
        Waist = 'Witful Belt',
        Legs = 'Inyanga Shalwar +2',
        Feet = 'Brioso Slippers +4',
    },
    Honor = {
        Main = 'Carnwenhan',
        Sub = 'Kali',
        Range = 'Marsyas',
        Head = 'Fili Calot +3',
        Neck = 'Mnbw. Whistle +1',
        Ear1 = 'Loquac. Earring',
        Ear2 = 'Etiolation Earring',
        Body = 'Fili Hongreline +3',
        Hands = 'Fili Manchettes +3',
        Ring1 = 'Stikini Ring +1',
        Ring2 = 'Kishar Ring',
        Back = 'Fi Follet Cape +1',
        Waist = 'Witful Belt',
        Legs = 'Inyanga Shalwar +2',
        Feet = 'Brioso Slippers +4',
    },
    Harp = {--use /forcestring in game to lock this on all songs, I personally just use Paeons
        Range = 'Daurdabla', -- This should be ur extra song harp, whichever you use
    },

    Foe = { -- Foe Lullaby. No Main/Sub: Lullaby keeps your weapons (SongWeapons); the instrument still swaps
        Range = 'Marsyas',
        Head = 'Brioso Roundlet +2',
        Neck = 'Mnbw. Whistle +1',
        Ear1 = 'Regal Earring',
        Ear2 = 'Fili Earring +1',
        Body = 'Fili Hongreline +3',
        Hands = 'Brioso Cuffs +4',
        Ring1 = 'Stikini Ring +1',
        Ring2 = 'Stikini Ring +1',
        Back = 'Null Shawl',
        Waist = 'Null Belt',
        Legs = 'Inyanga Shalwar +2',
        Feet = 'Bihu Slippers +4',
    },
    Horde = { -- Horde Lullaby. No Main/Sub: Lullaby keeps your weapons (SongWeapons); the instrument still swaps
        Range = 'Daurdabla',
        Head = 'Brioso Roundlet +2',
        Neck = 'Mnbw. Whistle +1',
        Ear1 = 'Regal Earring',
        Ear2 = 'Gersemi Earring',
        Body = 'Brioso Justau. +2',
        Hands = 'Inyan. Dastanas +2',
        Ring1 = 'Stikini Ring +1',
        Ring2 = 'Stikini Ring +1',
        Back = 'Null Shawl',
        Waist = 'Harfner\'s Sash',
        Legs = 'Inyanga Shalwar +2',
        Feet = 'Bihu Slippers +4',
    },
    Buff = { -- songs (enemy songs too, under Wind). Main/Sub: not on Lullaby (SongWeapons keeps yours)
        Main = 'Carnwenhan',
        Sub = 'Kali',
        Range = 'Loughnashade',
        Head = 'Fili Calot +3',
        Neck = 'Mnbw. Whistle +1',
        Ear1 = 'Loquac. Earring',
        Ear2 = 'Etiolation Earring',
        Body = 'Fili Hongreline +3',
        Hands = 'Fili Manchettes +3',
        Ring1 = 'Murky Ring',
        Ring2 = 'Moonlight Ring',
        Back = 'Fi Follet Cape +1',
        Waist = 'Witful Belt',
        Legs = 'Inyanga Shalwar +2',
        Feet = 'Brioso Slippers +4',
    },
    Paeon = {
        Main = 'Carnwenhan',
        Sub = 'Kali',
        Range = 'Loughnashade',
        Ear1 = 'Loquac. Earring',
        Ear2 = 'Etiolation Earring',
        Ring1 = 'Murky Ring',
        Ring2 = 'Kishar Ring',
        Back = 'Fi Follet Cape +1',
        Waist = 'Witful Belt',
        Legs = 'Inyanga Shalwar +2',
        Feet = 'Fili Cothurnes +3',
    },
    Dummy = {--you can also use /forcestring if you want
        Main = 'Carnwenhan',
        Sub = 'Ammurapi Shield',
        Range = 'Daurdabla',
        Ear1 = 'Loquac. Earring',
        Ear2 = 'Etiolation Earring',
        Ring1 = 'Murky Ring',
        Ring2 = 'Kishar Ring',
        Back = 'Fi Follet Cape +1',
        Waist = 'Witful Belt',
        Legs = 'Inyanga Shalwar +2',
        Feet = 'Fili Cothurnes +3',
    },
    March = {
        Main = 'Carnwenhan',
        Sub = 'Kali',
        Range = 'Loughnashade',
        Head = 'Fili Calot +3',
        Neck = 'Mnbw. Whistle +1',
        Ear1 = 'Loquac. Earring',
        Ear2 = 'Etiolation Earring',
        Body = 'Fili Hongreline +3',
        Hands = 'Fili Manchettes +3',
        Ring1 = 'Murky Ring',
        Ring2 = 'Moonlight Ring',
        Back = 'Fi Follet Cape +1',
        Waist = 'Witful Belt',
        Legs = 'Inyanga Shalwar +2',
        Feet = 'Brioso Slippers +4',
        },

    Madrigal = {
        Main = 'Carnwenhan',
        Sub = 'Kali',
        Range = 'Loughnashade',
        Head = 'Fili Calot +3',
        Neck = 'Mnbw. Whistle +1',
        Ear1 = 'Loquac. Earring',
        Ear2 = 'Etiolation Earring',
        Body = 'Fili Hongreline +3',
        Hands = 'Fili Manchettes +3',
        Ring1 = 'Murky Ring',
        Ring2 = 'Moonlight Ring',
        Back = 'Fi Follet Cape +1',
        Waist = 'Witful Belt',
        Legs = 'Inyanga Shalwar +2',
        Feet = 'Brioso Slippers +4',
    },
    Ballad = {
        Main = 'Carnwenhan',
        Sub = 'Kali',
        Range = 'Loughnashade',
        Head = 'Fili Calot +3',
        Neck = 'Mnbw. Whistle +1',
        Ear1 = 'Loquac. Earring',
        Ear2 = 'Etiolation Earring',
        Body = 'Fili Hongreline +3',
        Hands = 'Fili Manchettes +3',
        Ring1 = 'Murky Ring',
        Ring2 = 'Defending Ring',
        Back = 'Fi Follet Cape +1',
        Waist = 'Witful Belt',
        Legs = 'Inyanga Shalwar +2',
        Feet = 'Brioso Slippers +4',
    },
    Mambo = {
        Main = 'Carnwenhan',
        Sub = 'Kali',
        Range = 'Loughnashade',
        Head = 'Fili Calot +3',
        Neck = 'Mnbw. Whistle +1',
        Ear1 = 'Loquac. Earring',
        Ear2 = 'Etiolation Earring',
        Body = 'Fili Hongreline +3',
        Hands = 'Fili Manchettes +3',
        Ring1 = 'Murky Ring',
        Ring2 = 'Defending Ring',
        Back = 'Fi Follet Cape +1',
        Waist = 'Witful Belt',
        Legs = 'Inyanga Shalwar +2',
        Feet = 'Mou. Crackows +1',
    },

    Etude = {
        Main = 'Carnwenhan',
        Sub = 'Kali',
        Range = 'Loughnashade',
        Head = 'Mousai Turban',
        Neck = 'Mnbw. Whistle +1',
        Ear1 = 'Loquac. Earring',
        Ear2 = 'Etiolation Earring',
        Body = 'Fili Hongreline +3',
        Hands = 'Fili Manchettes +3',
        Ring1 = 'Murky Ring',
        Ring2 = 'Moonlight Ring',
        Back = 'Fi Follet Cape +1',
        Waist = 'Witful Belt',
        Legs = 'Inyanga Shalwar +2',
        Feet = 'Brioso Slippers +4',
    },
    Scherzo = {
        Main = 'Carnwenhan',
        Sub = 'Kali',
        Range = 'Loughnashade',
        Head = 'Fili Calot +3',
        Neck = 'Mnbw. Whistle +1',
        Ear1 = 'Loquac. Earring',
        Ear2 = 'Etiolation Earring',
        Body = 'Fili Hongreline +3',
        Hands = 'Fili Manchettes +3',
        Ring1 = 'Murky Ring',
        Ring2 = 'Moonlight Ring',
        Back = 'Fi Follet Cape +1',
        Waist = 'Witful Belt',
        Legs = 'Inyanga Shalwar +2',
        Feet = 'Fili Cothurnes +3',
    },

    Preshot = {
    },
    Midshot = {
    },
    Ws_Default = {
        Range = { Name = 'Linos', Augment = { [1] = 'Weapon skill damage +2%', [2] = 'Attack+13', [3] = 'STR+8' } },
        Head = 'Nyame Helm',
        Neck = 'Bard\'s Charm +2',
        Ear2 = 'Brutal Earring',
        Ear1 = 'Telos Earring',
        Body = 'Bihu Just. +4',
        Hands = 'Nyame Gauntlets',
        Ring1 = 'Ephramad\'s Ring',
        Ring2 = 'Ilabrat Ring',
        Back = { Name = 'Intarabus\'s Cape', Augment = { [1] = 'Phys. dmg. taken -10%', [2] = 'STR+30', [3] = 'Accuracy+20', [4] = 'Attack+20', [5] = 'Weapon skill damage +10%' } },
        Waist = 'Sailfi Belt +1',
        Legs = 'Nyame Flanchard',
        Feet = 'Nyame Sollerets',
    },

    ['Mordant Rime'] = {
        Range = { Name = 'Linos', Augment = { [1] = 'Weapon skill damage +2%', [2] = 'Attack+13', [3] = 'STR+8' } },
        Head = 'Nyame Helm',
        Neck = 'Bard\'s Charm +2',
        Ear2 = 'Regal Earring',
        Ear1 = 'Ishvara Earring',
        Body = 'Bihu Just. +4',
        Hands = 'Nyame Gauntlets',
        Ring1 = 'Ephramad\'s Ring',
        Ring2 = 'Metamor. Ring +1',
        Back = { Name = 'Intarabus\'s Cape', Augment = { [1] = 'Phys. dmg. taken -10%', [2] = 'STR+30', [3] = 'Accuracy+20', [4] = 'Attack+20', [5] = 'Weapon skill damage +10%' } },
        Waist = 'Sailfi Belt +1',
        Legs = 'Nyame Flanchard',
        Feet = 'Nyame Sollerets',
    },

    ['Savage Blade'] = {
        Range = { Name = 'Linos', Augment = { [1] = 'Weapon skill damage +2%', [2] = 'Attack+13', [3] = 'STR+8' } },
        Head = 'Nyame Helm',
        Neck = 'Bard\'s Charm +2',
        Ear2 = 'Regal Earring',
        Ear1 = 'Telos Earring',
        Body = 'Bihu Just. +4',
        Hands = 'Nyame Gauntlets',
        Ring1 = 'Ephramad\'s Ring',
        Ring2 = 'Sroda Ring',
        Back = { Name = 'Intarabus\'s Cape', Augment = { [1] = 'Phys. dmg. taken -10%', [2] = 'STR+30', [3] = 'Accuracy+20', [4] = 'Attack+20', [5] = 'Weapon skill damage +10%' } },
        Waist = 'Sailfi Belt +1',
        Legs = 'Nyame Flanchard',
        Feet = 'Nyame Sollerets',
    },

    ['Ruthless Stroke'] = { -- Ruthless Stroke (Mpu Gandring): guide Mid buff set with your gear. Moonshade: the engine's (Ear1 under 1750 TP);
                         -- Epaminondas's Ring -> Ephramad's Ring, Alabaster Mantle -> Intarabus's Cape (WSD)
        Range = { Name = 'Linos', Augment = { [1] = 'Weapon skill damage +2%', [2] = 'Attack+13', [3] = 'STR+8' } },
        Head = 'Nyame Helm',
        Neck = 'Bard\'s Charm +2',
        Ear2 = 'Hoxne Earring',
        Ear1 = 'Ishvara Earring',
        Body = 'Bihu Just. +4',
        Hands = 'Nyame Gauntlets',
        Ring1 = 'Ephramad\'s Ring',
        Ring2 = 'Ilabrat Ring',
        Back = { Name = 'Intarabus\'s Cape', Augment = { [1] = 'Phys. dmg. taken -10%', [2] = 'STR+30', [3] = 'Accuracy+20', [4] = 'Attack+20', [5] = 'Weapon skill damage +10%' } },
        Waist = 'Sailfi Belt +1',
        Legs = 'Nyame Flanchard',
        Feet = 'Nyame Sollerets',
    },

    Nitro = {--includes legs for soul voice as well
        Body = 'Bihu Just. +4',
        Legs = 'Bihu Cannions',
        Feet = 'Bihu Slippers +4',
    },

    TH = {
        Waist = 'Chaac Belt',
        Feet = 'Volte Boots',
    },
    Movement = {
        Feet = 'Fili Cothurnes +3',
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

-- No Dual Wield (sub not NIN/DNC): engaged = Genmei Shield, casting or not engaged = Ammurapi Shield.
local function FixSub(engaged)
    if gcinclude.CanDualWield() then return end
    gFunc.Equip('Sub', engaged and 'Genmei Shield' or 'Ammurapi Shield');
end

-- Lullaby always keeps main/sub (no TP loss); /songlock does the same for every enemy song. Instruments still swap in
-- Range (no TP loss either).
-- Buff songs always swap for full potency/duration. BG-Wiki Category:Enfeebling Songs.
-- Other spells (Absorb-TP, Cure, ...) while engaged keep the engaged sub: swapping Sub mid-fight loses TP.
local EnemySongs = T{'Requiem', 'Lullaby', 'Elegy', 'Finale', 'Threnody', 'Nocturne', 'Virelai'};
local function IsEnemySong(name)
    for _, v in ipairs(EnemySongs) do
        if string.contains(name, v) then return true end
    end
    return false;
end
local function SongWeapons(spell)
    if (spell.Skill == 'Singing') and (string.contains(spell.Name, 'Lullaby')
        or ((gcdisplay.GetToggle('SongLock') == true) and IsEnemySong(spell.Name))) then
        gFunc.Equip('Main', 'ignore');
        gFunc.Equip('Sub', 'ignore');
    elseif (spell.Skill ~= 'Singing') and (gData.GetPlayer().Status == 'Engaged') then
        FixSub(true);
    else
        FixSub(false);
    end
end

local ByName, Family = gcinclude.ByName, gcinclude.Family;

profile.OnLoad = function()
    gSettings.AllowAddSet = true;
    gcinclude.WeaponModes = {'None', 'Naegling', 'Carnwenhan'}; -- Weapon_CarnwenhanAcc goes on with /mset Acc; Hoxne is /hoxne
    gcinclude.DefaultWeapons = 'Naegling';
    gcinclude.settings.RefreshGearMPP = 0; -- no auto Idle_Refresh on this job; /autogear refresh 60 (or set it here) to turn it on
    -- Rules (/meeb edit, RULES): when this, wear that, as data. A rule with at = goes on where gcinclude.RulesAt(...) is in the handlers below.
    gcinclude.Rules = {
        { on = 'Default', at = 'Default 1', when = { toggle = { dt = true } }, wear = 'Dt' },
        { on = 'Default', at = 'Default 1', when = { toggle = { kite = true } }, wear = 'Movement', exact = true },
        { on = 'Ability', at = 'Ability 1', when = { name = { 'Troubadour', 'Nightingale', 'Soul Voice', 'Clarion Call' } }, wear = 'Nitro', exact = true },
        { on = 'Midcast', at = 'Midcast 1', when = { skill = 'Healing Magic', target = 'me' }, wear = 'Self_Cure', exact = true },
        { on = 'Midcast', at = 'Midcast 1', when = { skill = 'Dark Magic' }, wear = 'Enfeebling Magic', exact = true },
        { on = 'Midcast', at = 'Midcast 1', when = { skill = 'Singing' }, first = {
            { when = { name = { has = { "Army's Paeon III", "Army's Paeon IV", "Army's Paeon V" } } }, wear = 'Paeon', exact = true },
            { when = { name = { has = { 'Victory March', 'Advancing March' } } }, wear = 'March', exact = true },
            { when = { name = { has = { 'Blade Madrigal', 'Sword Madrigal' } } }, wear = 'Madrigal', exact = true },
            { when = { name = { has = 'Honor March' } }, wear = 'Honor', exact = true },
            { when = { name = { has = 'Aria of Passion' } }, wear = 'Aria', exact = true },
            { when = { name = { has = "Sentinel's Scherzo" } }, wear = 'Scherzo', exact = true },
            { when = { name = { has = { 'Dragonfoe Mambo', 'Sheepfoe Mambo' } } }, wear = 'Mambo', exact = true },
            { when = { name = { has = 'Ballad' } }, wear = 'Ballad', exact = true },
            { when = { name = { has = 'Etude' } }, wear = 'Etude', exact = true },
            { when = { name = { has = { "Army's Paeon", 'Goblin Gavotte' } } }, wear = 'Dummy', exact = true },
            { wear = 'Buff', exact = true },
        } },
        { on = 'Midcast', at = 'Midcast 1', when = { name = { has = { 'Requiem', 'Elegy', 'Threnody', 'Finale', 'Lullaby' } }, skill = 'Singing' }, wear = 'Wind', exact = true },
        { on = 'Midcast', at = 'Midcast 1', when = { skill = 'Singing' }, first = {
            { when = { name = { has = 'Horde Lullaby' } }, wear = 'Horde', exact = true },
            { when = { name = { has = 'Foe Lullaby' } }, wear = 'Foe', exact = true },
        } },
        { on = 'Midcast', at = 'Midcast 1', when = { skill = 'Singing', toggle = { forcestring = true } }, wear = 'Harp', exact = true },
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
    FixSub(player.Status == 'Engaged');
    gcinclude.CheckDefault ();
end

profile.HandleAbility = function()
    local ability = gData.GetAction();
    gcinclude.RulesAt('Ability 1');
    ByName(ability.Name); -- a set named after the ability, e.g. ['Soul Voice'] (over Nitro)
    gcinclude.CheckCancels();
    FixSub(gData.GetPlayer().Status == 'Engaged');
end

profile.HandlePrecast = function()
    local spell = gData.GetAction();
    gFunc.EquipSet(sets.Precast);
    ByName(spell.Skill .. '_Precast'); -- e.g. ['Singing_Precast'], ['Healing Magic_Precast']
    ByName(Family(spell.Name) .. '_Precast'); -- e.g. ['Honor March_Precast'], ['Stoneskin_Precast'], on top
    gcinclude.CheckCancels();
    SongWeapons(spell);
end

profile.HandleMidcast = function()
    local spell = gData.GetAction();
    gFunc.EquipSet(sets.Midcast);
    ByName(spell.Skill); -- e.g. ['Enhancing Magic'], ['Healing Magic'], ['Enfeebling Magic']
    gcinclude.RulesAt('Midcast 1');
    if not ByName(spell.Name) then ByName(Family(spell.Name)) end -- a set named after the spell or its family, e.g. ['Phalanx'], ['Cursna']
    gcinclude.CheckTH();
    SongWeapons(spell);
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
    ByName(ws.Name); -- e.g. ['Savage Blade'], then ['Savage Blade_<mset>']
    FixSub(gData.GetPlayer().Status == 'Engaged');
end

return profile;
