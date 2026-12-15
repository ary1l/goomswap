# Rules: when this, wear that

[Back to README](../README.md)

**Most swaps need no rule:** a set named after an action goes on by itself (`Savage Blade`, `Cure`), with its `/wm`
and `/mset` versions. Rules are the extras: Fealty while Cover is up, a body piece under 40% MP on nukes.

## In the editor

**RULES** (top of the set list) → **+ New rule**:

1. **When:** idle/fighting, casting, a job ability, a weapon skill, a shot, an item, your pet's move.
2. **If:** conditions from a menu (HP/MP/TP, buffs, target, modes, toggles, weather, zone...), all or any.
3. **Wear:** a set, or one item. Or **Cancel it** instead.

Later rules win a slot both name. **Off** keeps a rule unused.

## In the file

```lua
gcinclude.Rules = {
    { on = 'Default', when = { buff = 'Cover' }, wear = 'Fealty', exact = true },
    { on = 'Midcast', when = { skill = 'Elemental Magic', mpp = { le = 40 } }, wear = 'Mp_Body' },
    { on = 'Precast', when = { name = 'Stun', mpp = { lt = 10 } }, stop = true },
};
```

| Key | Means |
|---|---|
| `on` | `Default`, `Pet`, `Precast`, `Midcast`, `Ability`, `Weaponskill`, `Preshot`, `Midshot`, `Item` |
| `when` | every key must hold; `any = { {...}, {...} }` for one of |
| `wear`, `exact` | the set; `exact`: not its versions |
| `item` | one piece: `{ Head = 'Pixie Hairpin +1' }` |
| `layer = 'top'` | over MeebSwap's layers (still under `/lock`, holds, Incapacitated, Sleeping, Doomed) |
| `stop = true` | cancel the action (Precast, Ability, Weaponskill, Item, Preshot only) |

## Convert your code

The Rules page lists your job file's `if`s. **Convert** turns the ones it can into rules, after checking both give
the same gear over 400 test states per handler. The rest stays code, with why.

## Adopt a plain LuAshitacast file

Open it from the file name menu; the Rules page offers **Adopt**. Your code and sets stay; MeebSwap's layers are added.
