# Heuristic Learning Plan

**Status: not started.** Research from 2027-01-01, saved for later. Nothing here has been built or tested.

## Goal

Keep the Lua code as the policy, and let a coding agent improve it from automated match results instead of from bugs someone noticed while watching. No neural network is needed for the main loop.

**Approach:** copy the match infrastructure used for OpenAI Five (many games without graphics, in parallel), not its training.

## Research

| Finding | What it means for us |
|---|---|
| OpenAI Five used 256 GPUs and 128,000 CPU cores (2018 figures), about 180 years of play a day, over 10 months | We can't copy the training |
| The final version supported 17 heroes; item and skill order and the courier stayed scripted | It would not replace a 128-hero bot |
| Its games ran at about half real-time speed | Volume came from parallel games, not a faster simulator |
| dotaservice ran Dota without graphics, sped up, in Docker, with game state sent over a socket | A usable blueprint, but mostly 2018-19 work |
| The macOS Dota build of 2027-01-01 still contains `-botworldstatetosocket_radiant` / `_dire` | Promising; not tested |
| Heuristic learning had coding agents improve code policies on Atari and robot control | Fits this codebase. Known risks: overfitting, forgetting old fixes, code that grows messy |

**Throughput (arithmetic, not measured):** at `host_timescale 4` a 45-minute game takes about 11 minutes, so 8 parallel games would give roughly 40 an hour. Above about 5x, bots may act differently (see [DEBUG_COMMANDS.md](DEBUG_COMMANDS.md)).

**Win rate is noisy:** telling 55% from 50% takes several hundred games. Use detailed metrics day to day and win rate as an occasional final check.

## Phases

| Phase | Build | Move on when |
|---|---|---|
| 0. Feasibility | Start, speed up, finish and log one game without graphics | 10 games in a row finish unattended |
| 1. Measurement | Log each bot's decisions and the reasons; one report per game | It catches known bugs, e.g. the Spirit Bear walking home at full HP |
| 2. Match runner | Parallel games, old vs new code, swapping sides | Old vs old comes out even |
| 3. Agent loop | The agent proposes one change, tests it, keeps or rejects it, and records the result | Several real gains in one narrow area |
| 4. Tuning | Move key numbers into one parameter table and tune them automatically | Gains hold on heroes it wasn't tuned on |
| 5. Small ML (optional) | Small models for choices like fight or retreat, exported to Lua | They beat the tuned rules |

### Phase 0 starting point

Flags used by dotaservice, to be re-checked against the current build:

```
-dedicated -insecure -console -dev -nowatchdog -fill_with_bots
-botworldstatetosocket_radiant 12120 -botworldstatetosocket_dire 12121
-botworldstatetosocket_frames 5 -botworldstatesocket_threaded
+map start +sv_lan 1 +sv_cheats 1 +sv_hibernate_when_empty 0 +host_timescale 4
```

### Phase 1 metrics

- time spent walking home above 80% HP
- idle time
- last hits at 10 minutes
- unused items and unspent gold
- deaths while outnumbered

### Code changes needed

- The socket carries game state, not our reasons: print structured lines (mode, top desires, rule that decided) behind `Utils.DebugMode`.
- Both teams load the same `bots/` folder, so old vs new needs a switch on `GetTeam()`.
- Split large `GetDesire` functions into small named rules that return a score and a reason.
- Turn every fixed bug into a check over the logs.

## Decisions to make first

| Decision | Suggested default |
|---|---|
| Goal | Fix bad behavior first, then strength; optimizing only for wins could make bots unpleasant to play against |
| Hardware | Prove it on a Mac, then a personal Linux machine or rented server |
| First area | Laning, first 10 minutes, 10 fixed heroes |
| Approval | The agent commits to a branch; a person approves merges |
| Budget | Set a monthly limit for servers and agent usage before Phase 3 |

**Next step:** Phase 0. Its result decides the rest.

## Sources

- [OpenAI Five](https://openai.com/index/openai-five/) and [the paper](https://arxiv.org/abs/1912.06680)
- [dotaservice](https://github.com/TimZaman/dotaservice)
- [Learning Beyond Gradients](https://trinkle23897.github.io/learning-beyond-gradients/)
