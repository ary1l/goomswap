# A job file from the gear you own: `/meeb build`

[← Back to the README](../README.md)

`/meeb build` (or `/meeb build RDM`) takes the job's example and keeps only the gear you have. It writes
`<JOB>.proposed.lua` in your character folder; on your current job it opens in the editor.

1. Load a MeebSwap job file first ([Install](../README.md#install)).
2. `/meeb build`.
3. In the editor, **To fill** lists the slots left out: pick gear you own, **Save + reload**. Close instead and only
   the `.proposed.lua` is written.

| You | The line |
|---|---|
| have it | kept |
| have it with other augments | kept, your augments in a comment |
| have it in Safe, Storage, a slip... | kept, marked `move it to a wardrobe` |
| have another `+N` of it | swapped for yours, `-- example: ... +3` |
| don't have it | commented out, `not owned` |

The top of the file lists what's missing (your shopping list) and what to move.

**`/checksets`** checks your loaded job file the same way and changes nothing: misspelled items, empty sets, gear you
don't own or can't equip from.
