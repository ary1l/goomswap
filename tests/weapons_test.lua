-- Weapon holds in the engine, under LuAshitacast's own equip code (tests/harness).
local T = require('tests.lib')
local Engine = require('tests.harness.engine')

local ITEMS = {
    { 'Naegling', { 'Main', 'Sub' }, { Skill = 3 } }, { 'Thibron', { 'Main', 'Sub' }, { Skill = 3 } },
    { 'Regain Club', { 'Main', 'Sub' }, { Skill = 11 } }, { 'Nuke Staff', { 'Main' }, { Skill = 12 } },
    { 'Blurred Shield +1', { 'Sub' }, { ShieldSize = 1 } }, { 'Idle Shield', { 'Sub' }, { ShieldSize = 1 } },
    { 'Staff Grip', { 'Sub' }, { ShieldSize = 0 } }, { 'Idle Hat', { 'Head' } }, { 'Tp Hat', { 'Head' } },
    { 'Ws Hat', { 'Head' } }, { 'Fast Hat', { 'Head' } },
}
local CARRY = { 'Naegling', 'Thibron', 'Regain Club', 'Blurred Shield +1', 'Idle Shield', 'Nuke Staff', 'Staff Grip',
    'Idle Hat', 'Tp Hat', 'Ws Hat', 'Fast Hat' }

local function start(sub)
    return Engine.Start{ job = 'WAR', sub = sub or 'NIN', file = 'tests/fixtures/WAR.lua', items = ITEMS, carry = CARRY,
        spells = { { 'Stone', 'Elemental' } } }
end

T.test('the weapon mode goes on, dual wielding with /NIN', function()
    local g = start()
    g.default()
    T.eq(g.w:worn('Main'), 'Naegling'); T.eq(g.w:worn('Sub'), 'Thibron'); T.eq(g.w:worn('Head'), 'Idle Hat')
end)

T.test('without Dual Wield the mode\'s _1h set goes on', function()
    local g = start('WHM')
    g.default()
    T.eq(g.w:worn('Main'), 'Naegling'); T.eq(g.w:worn('Sub'), 'Blurred Shield +1')
end)

T.test('TP hold: at WeaponTPGuard+ TP a nuke keeps the weapons, below it the staff goes on', function()
    local g = start()
    g.w:set_status('Engaged')
    g.default()
    g.w:set_tp(1500)
    g.advance(1)
    g.default()
    local _, worn = g.act('Spell', 'Stone')
    T.eq(worn.Main, 'Naegling', 'held at 1500 TP')
    g.default()
    g.w:set_tp(300)
    g.advance(1)
    g.default()
    _, worn = g.act('Spell', 'Stone')
    T.eq(worn.Main, 'Nuke Staff', 'below the guard'); T.eq(worn.Sub, 'Staff Grip')
end)

T.test('idle weapons win out of combat; engaging past WeaponTPGuard puts the mode on (#111)', function()
    local g = start()
    g.command('/idleset Regain')
    g.default()
    T.eq(g.w:worn('Main'), 'Regain Club')
    g.w:set_tp(1500) -- Regain past the guard while idle: the idle weapon is held
    g.advance(1)
    g.default()
    T.eq(g.w:worn('Main'), 'Regain Club')
    g.w:set_status('Engaged')
    g.default()
    g.advance(1)
    g.default()
    T.eq(g.w:worn('Main'), 'Naegling', 'the mode goes on at engage'); T.eq(g.w:worn('Sub'), 'Thibron')
end)

T.test('an idle set naming only Sub keeps the mode\'s Main (#112)', function()
    local g = start()
    g.command('/idleset Refresh')
    g.default()
    T.eq(g.w:worn('Main'), 'Naegling'); T.eq(g.w:worn('Sub'), 'Idle Shield')
end)

T.test('Aftermath holds the weapons against idle swaps', function()
    local g = start()
    g.w:set_status('Engaged')
    g.default()
    g.w:add_buff('Aftermath: Lv.3')
    g.w:set_status('Idle')
    g.command('/idleset Regain')
    g.advance(1)
    g.default()
    T.eq(g.w:worn('Main'), 'Naegling', 'held by Aftermath')
    g.w:remove_buff('Aftermath: Lv.3')
    g.advance(1)
    g.default()
    T.eq(g.w:worn('Main'), 'Regain Club', 'Aftermath gone')
end)

T.test('Dual Wield lost (SJ Restriction) puts the _1h set on past the TP hold', function()
    local g = start()
    g.w:set_status('Engaged')
    g.default()
    g.w:set_tp(2000)
    g.advance(1)
    g.default()
    T.eq(g.w:worn('Sub'), 'Thibron')
    g.w:add_buff('SJ Restriction')
    g.advance(1)
    g.default()
    T.eq(g.w:worn('Sub'), 'Blurred Shield +1')
end)

T.test('a Sub the game refused (no Dual Wield) stays off for SubRefuseHold, then comes back', function()
    local g = start()
    g.default()
    T.eq(g.w:worn('Sub'), 'Thibron')
    gcinclude.OnSubRefused(g.w.byName['thibron'].Id)
    g.advance(1)
    g.default()
    T.eq(g.w:worn('Sub'), 'Blurred Shield +1', 'refused')
    g.advance(gcinclude.SubRefuseHold + 1)
    g.default()
    T.eq(g.w:worn('Sub'), 'Thibron', 'tried again')
end)
