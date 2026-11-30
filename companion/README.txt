GoomSwap Companion (preview)
============================

The whole set editor (/gcedit) in its own window, outside the game. Nothing to install: unzip and run.


SET UP (once)
-------------
1. Update GoomSwap: its common folder from https://github.com/ary1l/goomswap over your
   <Ashita>\config\addons\luashitacast\common   (replace the files when asked).
   The app needs GoomSwap's newest files: the game's side of the app's link is in them.
2. In game: /lac reload (or log in).
3. Run "GoomSwap Companion.exe" from this folder (keep the DLLs beside it).
   Start it before or after the game: they find each other by themselves within a few seconds.
   (/gcapp off in game stops the link until /gcapp on or the next game session.)


USE
---
- Every character with a GoomSwap job file loaded gets a button on the top strip; click one to edit its job file.
- It is the in-game editor itself: sets, rules, Bags, GoomSwap settings... all work the same.
- Save + reload saves the file; the game reloads it and the app reopens where you were.
- The first time, the game writes its item data to luashitacast\goomswap-cache (a few seconds),
  and item icons to luashitacast\goomswap-icons as the app needs them.
- /gcapp (no word) in game says whether it is connected.


NO GAME RUNNING (OFFLINE)
-------------------------
- The app keeps each character's last game data (bags, jobs, settings...). Started with no game, it opens
  the last character's job file from it; the strip's grey buttons are characters whose game isn't connected.
- Edit and Save as usual: the file is saved and opens again at once. The game uses it from its next
  /lac reload (or login).
- When that character's game connects and its files changed since it loaded them, an orange
  "Reload in game" button shows on the strip: one click reloads it there.
- Things only the game can do (moving gear, /lac gear, Packer) say so instead.


GOOD TO KNOW
------------
- It only listens on 127.0.0.1:24250 (this PC).
- Closing with unsaved edits warns once; close again to quit without them.
- Switching character with unsaved edits is blocked: save or undo first.
- A rule's "conditions hold now" says "checked in game" here (the app can't test them live).
- After a game update brings new items, the game makes its item data again by itself (a few seconds).
- Behind the game it draws at about 20 frames a second, to stay light.


Built with LOVE 11.5 (zlib license: license.txt) and cimgui-love (MIT: cimgui-love-LICENSE.md).
