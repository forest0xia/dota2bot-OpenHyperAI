# Open Hyper AI (OHA) - Dota 2 Bot Scripts

**The most feature-rich custom bot script for Dota 2.** Play against bots that actually fight, farm, push, and use items intelligently.

> **To play:** Create a **Custom Lobby** and select **Local Host** as the server location. Bots should have names ending with **".OHA"** when installed correctly.

[Steam Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=3246316298) | [GitHub](https://github.com/forest0xia/dota2bot-OpenHyperAI) | [Feature Requests](https://github.com/forest0xia/dota2bot-OpenHyperAI/issues?q=is%3Aissue+is%3Aopen+%5BFeature+request%5D)

![Open Hyper AI on the Steam Workshop](asset/images/steam-workshop-page.jpg)

## Features

- **All heroes and roles** - including Bex & Bogg, Largo, Kez, Invoker, Meepo and Lone Druid; fixed pos 1-5 lanes
- **10+ game modes** - All Pick, Turbo, Captains Mode, 1v1 Mid, All Random Deathmatch and [more](https://github.com/forest0xia/dota2bot-OpenHyperAI/discussions/72)
- **Dynamic difficulty (FretBots mode)** - bonuses that scale with difficulty for a real challenge, plus neutral items and an AI chatbot
- **Group pushing** - 4 bots meet behind the wave and push together, with breaks to farm the lanes: after laning when the enemy team is all bots, from 35 min against humans. In every game, bots end it once too few enemies are alive to stop them
- **Push on ping** - ping an enemy tower, barracks or the Ancient and the bots that can reach it go there for 30 s
- **Team chat** - bots announce pushes, defends and Roshan, and answer pings (en/zh/ru/ja)
- **Customizable** - names, roles, picks, bans, item and skill builds

## Quick Start

1. Subscribe on the [Steam Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=3246316298).
2. Create a **Custom Lobby** with server location **Local Host**.
3. Start the game; bots pick and play.

| Also | How |
|---|---|
| FretBots mode | [Manual guide](https://github.com/forest0xia/dota2bot-OpenHyperAI/discussions/68), or the install scripts for Windows, macOS and Linux in [Install-to-vscript](bots/Install-to-vscript/README.md) |
| Offline / LAN | [Start from the console](https://github.com/forest0xia/dota2bot-OpenHyperAI/discussions/135) |
| Uninstall | Unsubscribe; for manual installs see [Install-to-vscript](bots/Install-to-vscript/README.md#uninstall) |

## In-Game Commands

| Command | Effect |
|---|---|
| `!pos X` | Swap roles with a bot (`!pos 2` = you play mid) |
| `!Xpos Y` | Move bot X to position Y (`!3pos 5`) |
| `!pick HERO` | Pick a hero (`/all !pick sniper` picks for the enemy) |
| `!ban HERO` | Ban a hero |
| `!sp XX` | Bot language: `en`, `zh`, `ru`, `ja` |

Chain commands with `;` (`!pick io; !ban sniper`). Use [internal names](https://github.com/forest0xia/dota2bot-OpenHyperAI/discussions/71) when short names clash.

## Roles

Lobby slot order sets positions 1-5.

| Lane | Positions |
|---|---|
| Safe lane | Pos 1 carry + pos 5 hard support |
| Mid | Pos 2 |
| Offlane | Pos 3 + pos 4 soft support |

## Customization

| What | File |
|---|---|
| Picks, bans, names, roles | [Customize/general.lua](bots/Customize/general.lua) |
| Per-hero items and skills | [Customize/hero/](bots/Customize/hero/viper.lua) |
| FretBots difficulty | [FretBots/SettingsDefault.lua](bots/FretBots/SettingsDefault.lua) |

To keep settings across Workshop updates, copy `Customize` to `<Steam>/steamapps/common/dota 2 beta/game/dota/scripts/vscripts/game/Customize`.

## Troubleshooting

| Problem | Fix |
|---|---|
| Settings ignored | If `vscripts/game/Customize/general.lua` exists, only that file is read (the Windows installer creates it). |
| A pick or ban ignored | Use quoted internal names with a comma: `'npc_dota_hero_pudge',`. |
| Bots lost the `.OHA` suffix | A Lua syntax error in your settings. Launch with `-console` to see it. |
| Linux: "Script not found" | Names are case-sensitive: `script_reload_code bots/FretBots`. |
| macOS: crash at the horn | A Dota bug on Apple Silicon. Enable cheats, and once in game paste `sv_cheats 1;tv_stop true` in the console, every game ([details](docs/DEBUG_COMMANDS.md#macos-crash-after-the-horn)). |

## Development

| Doc | Contents |
|---|---|
| [ARCHITECTURE.md](docs/ARCHITECTURE.md) | Code map, naming, every system |
| [SCRIPT_PATHS.md](docs/SCRIPT_PATHS.md) | Local dev and Workshop run from different folders: rules for loading files |
| [LOBBY_BOTS_WORKAROUND.md](docs/LOBBY_BOTS_WORKAROUND.md) | Lobby always uses default bots: start from the console |
| [PATCH_UPDATE_GUIDE.md](docs/PATCH_UPDATE_GUIDE.md) | Runbook for a new Dota patch |
| [BOT_API_REFERENCE.md](docs/BOT_API_REFERENCE.md) | Valve bot API with examples |
| [PERFORMANCE.md](docs/PERFORMANCE.md) | FPS rules: call frequency, caching, throttling |
| [DEBUG_COMMANDS.md](docs/DEBUG_COMMANDS.md) | Test commands and crash triage |
| [CLAUDE.md](CLAUDE.md) | Guide for AI-assisted changes |

**Build.** Part of `bots/` is generated from `typescript/`. Edit the TS when it exists, then:

| Command | Does |
|---|---|
| `npm run build` | Compile TS to Lua |
| `npm run debug:on` / `debug:off` | Set `DebugMode`, then build |
| `npm run release` | Build with `DebugMode = false` |

**Layout** (root is `<Steam>/steamapps/common/dota 2 beta/game/dota/scripts/vscripts`):

```
bots/
  hero_selection.lua               picks and bans
  bot_generic.lua                  per-bot entry point
  ability_item_usage_generic.lua   ability and item use
  item_purchase_generic.lua        item purchasing
  mode_*_generic.lua               modes: laning, farm, push, defend, roam...
  BotLib/hero_*.lua                per-hero builds and spell logic
  FunLib/                          shared libraries (jmz_func, aba_item, aba_push, aba_defend...)
  FretBots/                        FretBots mode
  Customize/                       user settings
typescript/                        TS sources and post-build scripts
game/Customize/                    settings that survive updates
docs/                              developer docs
```

**References**

| Source | For |
|---|---|
| [Liquipedia Cheats](https://liquipedia.net/dota2/Cheats) | `item_*` and hero internal names |
| [npc_abilities.txt](https://raw.githubusercontent.com/dotabuff/d2vpk/master/dota_pak01/scripts/npc/npc_abilities.txt) | Ability names and values |
| [Modifier names](https://developer.valvesoftware.com/wiki/Dota_2_Workshop_Tools/Scripting/Built-In_Modifier_Names) | `modifier_*` buffs and debuffs |
| [Patch data API](https://www.dota2.com/datafeed/patchnoteslist?language=english) | Patch notes as JSON |
| [Valve bot scripting](https://developer.valvesoftware.com/wiki/Dota_Bot_Scripting) | Official intro |
| [moddota Lua bots](https://docs.moddota.com/lua_bots/) / [enums](https://moddota.com/api/#!/vscripts/dotaunitorder_t) | Community API docs |
| [Dota2 AI tutorial](https://www.adamqqq.com/ai/dota2-ai-devlopment-tutorial.html) | Guide by adamqqq |

## Roadmap

- Smarter laning, pushing and ganking
- Stronger casting for complex heroes (Invoker, Rubick, Morphling)
- Better play for bugged heroes (Dark Willow, IO, Lone Druid, Muerta)
- Full game-mode support and patch updates
- Valve's API limits what scripted bots can do; ML/LLM bots are the long-term goal ([feedback to Valve](https://www.reddit.com/r/DotA2/comments/1ezxpav/))

## Contribute & Support

- PRs welcome on [GitHub](https://github.com/forest0xia/dota2bot-OpenHyperAI). New work goes in TypeScript.
- Personal item or skill builds don't need a PR; tweak them locally.
- [Buy me a coffee](https://github.com/forest0xia/dota2bot-OpenHyperAI/discussions/74)

## Credits

Built on top of Valve's default bots + contributions from many talented authors:

- New Beginner AI ([dota2jmz@163.com](mailto:dota2jmz@163.com))
- Tinkering About ([ryndrb](https://github.com/ryndrb/dota2bot))
- Ranked Matchmaking AI ([adamqqq](https://github.com/adamqqqplay/dota2ai))
- fretbots ([fretmute](https://github.com/fretmute/fretbots))
- BOT Experiment (Furiospuppy)
- ExtremePush ([insraq](https://github.com/insraq/dota2bots))
- And all other contributors who made bot games better
