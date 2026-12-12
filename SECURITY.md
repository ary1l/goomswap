# Security

## What goes over the network

- **The game and the app** talk only on `127.0.0.1` (port 24250), your own PC, after both prove they share a local key.
- **Updates** come from GitHub: this project's releases (ary1l/goomswap, ary1l/goomui), Thorny's LuAshitacast, and,
  if you turn them on, DecentWarp (ary1l/decentwarp) and Bryenne's Tourist pictures. LuAshitacast and goomui's
  pictures and icons are pinned: each file is checked against a fixed hash before anything goes in. Files an update
  replaces are kept in backup folders.
- **Signed releases**: public releases can be signed with the owner's key, which is kept off GitHub. Once the app
  carries that key, it puts in only a release whose every file matches the signed list. Dev and alpha builds (testers
  only) are not signed.
- **Tester builds** (dev and alpha) come from GoomSuite's private repositories. The tester key you enter is kept in
  the app's folder on your PC and sent only to `api.github.com`, for those repositories.
- **Version info**, once a day, to GoomSuite's relay (`goomsuite-report.aryllcycle.workers.dev`): a random ID made
  by the app, the app's, GoomSwap's and goomui's versions, which builds you get (stable, dev, alpha), and a name only
  if you typed one. No IP address is kept, and an ID is dropped 30 days after its last ping. It's on by default; turn
  it off at Home > Send version info.
- **Bug reports** go only when you press Send: to the same relay, which posts them as a **public** issue on
  ary1l/goomswap. A report holds what you wrote and what the report window shows (versions, zone, job, recent
  errors). Names of people in your party (yours too), the Ashita folder and your Windows user name are replaced
  before it is sent. No account or email.

Nothing else is sent: not your files, your gear sets or your chat.

## Reporting a problem

Found a security problem? Report it privately: **Security** tab > **Report a vulnerability**. Please keep details out
of public issues.
