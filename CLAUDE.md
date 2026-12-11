# GoomSwap: rules for agents

Read all of this before touching anything. The owner tests in game; you can't.

## Owner's preferences
- Brief. Fewest tokens. No fluff.
- Do not guess. Verify every game or Ashita fact before writing code that depends on it. Sources:
  - bgwiki.com
  - ffxiah.com forums
  - ffxiclopedia
  - atom0s' GitHub (especially XiPackets)
  - Ashita / LuAshitacast docs, especially Thorny's and atom0s'.
  Say which source you used. If you can't verify something, ask.
- Ask when the request is unclear. Don't build something big on an assumption.

## Repos
- **ary1l/goomswap** (this repo) holds three things:
  - The GoomSwap engine: `common/*.lua`, the LuAshitacast job helpers.
  - Job files.
  - The companion app: `companion/` (LÖVE + cimgui, built as a fused exe by `companion/build/build.sh`).
- **ary1l/GoomUI** is the goomui Ashita addon. Its pictures live on the orphan branch `assets`.

## Branches and releases (strict)
- All work goes to **`dev`**, in both repos.
  - Every push to `dev` builds the `dev-build` pre-release (`.github/workflows/dev.yml`). Players on "Dev builds" (the app: Ctrl+Shift on Home) get it.
  - For about a minute after a push, the dev-build release is being remade, so the app may report not found or an old zip. That is normal.
- **Never push to `main` and never open a PR to `main`** unless the owner says so in that chat. Main is stable; the owner merges after testing in game.
- **Never bump the version** unless the owner asks for a release. A bump on main publishes a release to every player:
  - goomswap: `gcinclude.Version` in `common/gcinclude.lua` (a change on main triggers `release.yml`).
  - goomui: `addon.version` in `goomui.lua`.
- If your session gave you a `claude/...` branch, still commit to and push `dev`. Don't leave work on side branches.
- Before you start: `git fetch origin dev && git checkout dev && git pull --ff-only`. Another agent may have pushed.
- Before you push: `git pull --ff-only origin dev`. If that fails, merge; never force-push.

## Commit messages are the release notes
`dev.yml` and the app show `git log --format='- %s'` as "What's new". So:
- Write one plain subject line a player understands, starting with the area, e.g. `App Hotbars: ...` or `Timers: ...`.
- Use one commit per feature or fix.
- End with the session's Co-Authored-By / Claude-Session lines.

## Checks before every push
- Run `luajit -bl <file> >/dev/null` on every Lua file you changed. It must compile.
- Check that you made no new globals. List the GGET names in `luajit -bl <file>`; only builtins and the known globals are allowed:
  - `gFunc`, `gProfile`, `gcmove`, `GcEditLook`, `ImGuiCol_Button`.
  - Ashita globals in goomui.
- A local function must be defined above its first use. A call to a later local looks up a global, which is nil at runtime: this crashed the Log button once.
- New app files (pictures etc.) must also be added to the `cp` line in `companion/build/build.sh`.
- Don't claim something works in game. Say it compiles and the owner should test it.

## What you can't do here (the session's GitHub proxy blocks it)
You can't delete branches or releases, push tags, or create releases. Only REST `gh api` works. Tell the owner to do those things in the GitHub web UI.

## Hand off
Before you end, or when the owner says they're switching chats, update **State** below and push it to `dev`. Fill in:
- What changed, by commit subject.
- What is untested in game.
- What is pending or promised.
- Anything the owner asked for that isn't done.

Keep it under 25 lines and replace stale lines; don't append forever.

## State (update me)
- Stable: 0.98.0.7 (goomswap and goomui). The next release, 0.98.0.8, waits for the owner's go.
- On dev, untested in game:
  - Sortie radar.
  - Hotbar saved job layouts (goomui).
  - Copy hotbar layout to all characters.
  - Target / timer / recast previews.
  - Target panel dedupe.
  - App: see-through panels, backdrops (forest, rain, meeble, grape) and the Look sliders.
  - App Updates: check every N hours, Install on its own (opt-in).
  - App Hotbars: slots fill the panel; slot editor under the grid (other agent, commit 4a49951).
- 0.98.0.8 will also bring the stable fix for the Log button crash, and the Dev builds option.
- Stale branches for the owner to delete (all merged or superseded):
  - goomswap: claude/app-update-move-*, app-update-new-*, hb-editor-ctx-*, v0987-*, cool-mendel-2xw5ti.
  - GoomUI: claude/sp-icons-*, st-queued-*, v0987-*.
