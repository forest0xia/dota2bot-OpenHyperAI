# Where the script runs from: local dev and Workshop

The same files run from different folders. Code that works in local dev can fail for subscribers, so **check every new file load against both**.

Root below = `<Steam>/steamapps/common/dota 2 beta/game/dota/scripts/vscripts`

| | Local dev script | Workshop subscriber |
|---|---|---|
| Lobby choice | Local Dev Script | Open Hyper AI |
| Console start: `dota_bot_practice_script` | `0` (not `1`, see [the workaround](LOBBY_BOTS_WORKAROUND.md)) | `3246316298` |
| Folder that runs | `<root>/bots` (a link to this repo on the dev machine) | `<Steam>/steamapps/workshop/content/570/3246316298` |
| `GetScriptDirectory()` | `bots`, or the full path to `<root>/bots` (seen in macOS logs) | the full Workshop path |
| Does `<root>/bots` exist? | yes | **not unless they ran an installer** |
| Can the code be edited or newer than the release? | yes | no, only what was last uploaded |

## Rules

1. **Load our own files through `GetScriptDirectory()`**, for example `require( GetScriptDirectory()..'/FunLib/utils' )`. Never write `require('bots/...')` or `require('bots.…')` in code the bots run. It works in local dev and fails for subscribers, or silently loads a different, older copy from `<root>/bots`.
2. **`GetScriptDirectory() == 'bots'` is a special case, not "is local".** When it is exactly `bots`, use the dotted form, as `FunLib/custom_loader.lua` does (`require('bots.Customize.general')`). Do not compare or cut up the path for anything else.
3. **Load user settings only through `FunLib/custom_loader.lua`**, and per-hero ones through `J.SetUserHeroInit`. See the order below.
4. **File names are case-sensitive on Linux.** Match the case exactly.
5. **Everything needed must be inside `bots/`.** Subscribers get only that folder. Nothing may depend on the repo's `game/`, `typescript/` or `docs/`.
6. **TypeScript:** import from `bots/...`. The build rewrites it to `GetScriptDirectory()..`. Check the generated Lua when you add an import.

Two deliberate exceptions:

- **FretBots and Buff** (`FretBots.lua`, `FretBots/`, `Buff/`) use fixed `bots.` paths. They run in the game server's Lua, started with `script_reload_code bots/FretBots`, where `GetScriptDirectory` does not exist and is set to `bots`. So FretBots **needs `<root>/bots`**, which is what the installers create. Files used by both sides, such as `localization.lua` and `custom_loader.lua`, must work in both.
- **`game/botsinit`** comes with Dota.

## Which settings file is read

`game/Customize/...` is looked up under `<root>`, whichever copy of the script is running:

1. `<root>/game/Customize/general.lua`
2. otherwise `Customize/general.lua` inside the running script's folder

Per-hero files (`Customize/hero/<name>.lua`) follow the same order.

- **The first file wins completely.** The two are not merged. An old copy may lack new settings, so code must handle a missing value.
- **It also applies to the Workshop version.** On a dev machine, test picks in `<root>/game/Customize` change Workshop games too. Move that folder away to see what a new subscriber sees.
- The Windows installers copy `Customize` there. The macOS and Linux installers only link `<root>/bots`.

## Before a release

- [ ] Search for fixed paths. Apart from `localization.lua`, `custom_loader.lua` and `game/botsinit`, this should print nothing:
  ```
  grep -rnE "(require|dofile|loadfile) *\(? *['\"](bots|game)[./]" bots --include='*.lua' | grep -vE "^bots/(FretBots|Buff)[/.]"
  ```
- [ ] Play one local game (console script `0`, or Local Dev Script in a lobby).
- [ ] After the upload, let Steam update the subscribed copy and play one game with `3246316298`. Move `<root>/bots` and `<root>/game/Customize` away first, so nothing falls back to the local copy.
- [ ] In the console log, `Radiant bot scripting using script path ...` shows the folder that ran. Look for `Script Runtime Error` and `module ... not found` with that path.

**A fix in this repo reaches subscribers only after a Workshop upload.** When someone reports a bug, check which copy they run first.
