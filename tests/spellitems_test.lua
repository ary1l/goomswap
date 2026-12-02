-- Spells only an item makes castable (gcinclude.SpellItems): the item goes on for precast and midcast, and the
-- spell is cancelled when it isn't carried.
local T = require('tests.lib')
local Engine = require('tests.harness.engine')

local ITEMS = {
    { 'Naegling', { 'Main', 'Sub' }, { Skill = 3 } }, { 'Blurred Shield +1', { 'Sub' }, { ShieldSize = 1 } },
    { 'Daybreak', { 'Main', 'Sub' }, { Skill = 11 } }, { 'Twilight Cloak', { 'Body' } },
    { 'Crepuscular Cloak', { 'Body' } }, { 'Marsyas', { 'Range' } }, { 'Loughnashade', { 'Range' } },
    { 'Idle Hat', { 'Head' } }, { 'Fast Hat', { 'Head' } }, { 'Idle Body', { 'Body' } },
}
local SPELLS = { { 'Dispelga', 'Enfeebling' }, { 'Impact', 'Elemental', { Element = 7 } },
    { 'Honor March', 'Singing', { Type = 5 } }, { 'Aria of Passion', 'Singing', { Type = 5 } } }

local function start(carry)
    local base = { 'Naegling', 'Blurred Shield +1', 'Idle Hat', 'Fast Hat', 'Idle Body' }
    for _, c in ipairs(carry or {}) do base[#base + 1] = c end
    local g = Engine.Start{ job = 'WAR', sub = 'WHM', file = 'tests/fixtures/WAR.lua', items = ITEMS, carry = base,
        spells = SPELLS }
    g.w:wear('Body', 'Idle Body')
    g.default()
    return g
end

T.test('Dispelga: Daybreak in Main', function()
    local g = start({ 'Daybreak' })
    local went, worn = g.act('Spell', 'Dispelga')
    T.ok(went); T.eq(worn.Main, 'Daybreak')
end)

T.test('Impact: a cloak the sets put on stays; else the first carried; Head goes empty', function()
    local g = start({ 'Twilight Cloak', 'Crepuscular Cloak' })
    local went, worn = g.act('Spell', 'Impact')
    T.ok(went); T.eq(worn.Body, 'Twilight Cloak', 'the Impact set\'s'); T.eq(worn.Head, nil, 'headgear off')
    g = start({ 'Crepuscular Cloak' }) -- the set's Twilight Cloak isn't carried
    went, worn = g.act('Spell', 'Impact')
    T.ok(went); T.eq(worn.Body, 'Crepuscular Cloak'); T.eq(worn.Head, nil)
end)

T.test('Honor March and Aria of Passion: their instrument in Range', function()
    local g = start({ 'Marsyas', 'Loughnashade' })
    local _, worn = g.act('Spell', 'Honor March')
    T.eq(worn.Range, 'Marsyas')
    g.default()
    _, worn = g.act('Spell', 'Aria of Passion')
    T.eq(worn.Range, 'Loughnashade')
end)

T.test('not carried: cancelled before any gear moves, and said why', function()
    local g = start()
    local before = g.worn()
    local went, worn = g.act('Spell', 'Impact')
    T.no(went, 'Impact went without a cloak')
    T.eq(worn.Head, before.Head, 'gear moved'); T.eq(worn.Body, before.Body, 'gear moved')
    T.ok(g.said('Impact needs Crepuscular Cloak or Twilight Cloak'), 'no reason in chat')
end)
