# Dimension Shift: Testing and feedback history

Dated entries, oldest first: what was tested, by whom, what was found, and what changed (or why
not). Commit links go to this repository. "Claude" is the coding agent (Claude Code); "Max" is me.

C = `https://github.com/MaxBrickman06/Dimension-Shift-Project-3-/commit/`

## How the game is tested

- **Automated tests** (`tests/`, 13 suites, each run headless with one command; see the README's
  Testing section). The most important is `levels_test.gd`: a bot plays every built-in level with
  simulated key presses and checks that it reaches the goal and every coin. Each new mechanic or
  bug fix added checks to the suite it belongs to, and all suites were run before each push.
- **Rendered screenshots** (`tests/screenshots.gd`, `tests/unroll_shots.gd`) that Claude looked at
  before committing visual changes.
- **Play-testing** by me after each push, and by a classmate through the course's feedback round.

## Log

| Date | Who tested | What was tested | What was found | What changed (or why not) |
|---|---|---|---|---|
| 22 Oct | Claude | First prototype: scripted playthroughs of the 3 levels, editor click/drag tests | Headless windows are 64×64 px, so editor click tests missed everything | Tests set the window to 1280×720; editor tests run under a virtual display. Tests arrived with the project import, [be93850](https://github.com/MaxBrickman06/Dimension-Shift-Project-3-/commit/be93850) |
| 30 Oct | Claude | `levels_test` on the new 10-level set | All 10 solvable by the bot | Levels 1-10 kept ([be93850](https://github.com/MaxBrickman06/Dimension-Shift-Project-3-/commit/be93850)) |
| 3 Nov | Claude | Screenshots of level select, 3D and 2D views for Project 3.1 | Nothing broken | — |
| 5 Nov | Max | Fullscreen (F11) while running from the Godot editor | Nothing happened; terminal said "Embedded window only supports Windowed mode" | Detect the embedded Game tab and show a notice explaining how to turn it off: [83e3a29](https://github.com/MaxBrickman06/Dimension-Shift-Project-3-/commit/83e3a29) |
| 5 Nov | Max | Moving platforms in 2D | Flattening under a moving platform let it pass through the player | Crushing now kills the player and restarts the level; `mechanics_test` checks riding never counts as crushing: [6c6cb41](https://github.com/MaxBrickman06/Dimension-Shift-Project-3-/commit/6c6cb41) |
| 5 Nov | Claude (screenshots) | HUD after adding coins | Coin counter and controls help drawn off-screen | Placed them by offsets from their anchors, so they sit in the corners at any window size: [4ca96c6](https://github.com/MaxBrickman06/Dimension-Shift-Project-3-/commit/4ca96c6) |
| 5 Nov | Claude (screenshots) | Ice and honey look | They washed out to white and yellow under the bright sky | Toned down: [9f6aa08](https://github.com/MaxBrickman06/Dimension-Shift-Project-3-/commit/9f6aa08) |
| 6 Nov | Max | Round wall level | Could collect the goal through the cylinder from the wrong side | Pickups on a round wall measure distance around the wall: [5a8ace9](https://github.com/MaxBrickman06/Dimension-Shift-Project-3-/commit/5a8ace9) |
| 6 Nov | Max | Level editor | Couldn't drag platforms up/down at all; no undo | Y dragging, Ctrl/Shift axis keys: [7495495](https://github.com/MaxBrickman06/Dimension-Shift-Project-3-/commit/7495495); undo/redo: [db7d5d5](https://github.com/MaxBrickman06/Dimension-Shift-Project-3-/commit/db7d5d5) |
| 6 Nov | Claude | `levels_test` on new levels 15-24 | Double jumps failed in the bot; cause was the bot releasing jump a frame early (a test bug, not a game bug) | Fixed the bot. Screenshots showed oversized ledges round the towers: slimmed in [cd2f3e7](https://github.com/MaxBrickman06/Dimension-Shift-Project-3-/commit/cd2f3e7) |
| 10 Nov | Claude | Exported Windows build | Controls listed in the first install guide didn't match the real bindings | Corrected before release: [0ba9260](https://github.com/MaxBrickman06/Dimension-Shift-Project-3-/commit/0ba9260) |
| 18 Nov | Classmate (course feedback round) | Played the Windows build; extracted the .pck to play on a Mac | 1. Unflattening in mid-air snaps you to the depth you flattened at (falls into the void in level 10). 2. Gaps beside the block leading to a round wall stop F working. 3. Levels 13 (ice) and 15 (one-way planks) can be skipped in 2D without learning the mechanic. Also: add a macOS export. | 1: [6365871](https://github.com/MaxBrickman06/Dimension-Shift-Project-3-/commit/6365871), plus choosing the overlapping platform nearest your depth [b2cde40](https://github.com/MaxBrickman06/Dimension-Shift-Project-3-/commit/b2cde40). 2: [05c80f2](https://github.com/MaxBrickman06/Dimension-Shift-Project-3-/commit/05c80f2). 3: a pillar blocks the 2D shortcut in 13 [ef87061](https://github.com/MaxBrickman06/Dimension-Shift-Project-3-/commit/ef87061); 15 now needs jumping up through planks [2aa31e1](https://github.com/MaxBrickman06/Dimension-Shift-Project-3-/commit/2aa31e1). Mac: [a0a8ac0](https://github.com/MaxBrickman06/Dimension-Shift-Project-3-/commit/a0a8ac0). Each fix has a regression test. |
| 18 Nov | Max | Level 11 and round walls after those fixes | Still gaps to fall into beside the cylinder; a wall behind the cylinder blocked attaching ("obstructing") | Start platform extended under the wall [ab06f65](https://github.com/MaxBrickman06/Dimension-Shift-Project-3-/commit/ab06f65); walls behind the cylinder no longer block it [3672dca](https://github.com/MaxBrickman06/Dimension-Shift-Project-3-/commit/3672dca) |
| 25 Nov | Max | Round walls; ice and honey | Collided with invisible parts of blocks while on a round wall; ice and honey too subtle | Blocks solid exactly where shown, new `wrap_collision_test` [22b519c](https://github.com/MaxBrickman06/Dimension-Shift-Project-3-/commit/22b519c); much stronger surfaces [cd7e7d7](https://github.com/MaxBrickman06/Dimension-Shift-Project-3-/commit/cd7e7d7) |
| 25 Nov | Max (request) | Music | Asked for free-to-use music, properly credited | **Not** taken from the web: original music generated in code instead, so there's no licence to follow or get wrong: [ed58ee4](https://github.com/MaxBrickman06/Dimension-Shift-Project-3-/commit/ed58ee4) |
| 1 Dec | Max | Installed build from the `INSTALL` branch | No sound or music | `audio_test` passed on the source, so the cause was the downloads: they were built before sound was added. Rebuilt and republished: [2ad916b](https://github.com/MaxBrickman06/Dimension-Shift-Project-3-/commit/2ad916b) |
| 2 Dec | Max | Level 21 (Honeycomb) | Impossible: the metal ledge was too high even with a double jump | Lowered the tower steps in levels 21 and 24; `levels_test` now checks each step from the jump physics with human timing, since the bot jumps frame-perfectly: [bcf8cc4](https://github.com/MaxBrickman06/Dimension-Shift-Project-3-/commit/bcf8cc4) |
| 2 Dec | Claude | Profiling the game loop | Level select redrew every thumbnail every frame; the flat round-wall view did needless work per frame | Cut both, measured before and after: [5f7d2bd](https://github.com/MaxBrickman06/Dimension-Shift-Project-3-/commit/5f7d2bd) |
| 2 Dec | Max | Flat round-wall view | Platforms at the strip's edges flickered in and out | Fade them smoothly instead: [0570e3f](https://github.com/MaxBrickman06/Dimension-Shift-Project-3-/commit/0570e3f) |
| 4 Dec | Max | Full install-to-store run for the demo video, from a clean install off the `INSTALL` branch | Recorded install, character, store, levels 1-3, the editor and buying items as one take, following a written script | Video: https://youtu.be/KU9zh3JzCi0 |
| 4 Dec | Claude | Every suite on the final code, including the two that need a window (run under a virtual display), plus the scenario screenshots | `editor_test` failed one check: it expected level 5 to have 4 signs, but the 2 Dec sign trim left it 3. It had been missed because that suite needs a window and wasn't run on 2 Dec | The test now counts the level's signs instead of hard-coding them: [fcb15e1](https://github.com/MaxBrickman06/Dimension-Shift-Project-3-/commit/fcb15e1). All suites pass (below) |

## Final test run (4 Dec 2026)

Godot 4.7.1 on the final code (11 suites headless, 2 under a virtual display):

| Suite | Covers | Checks passed | Failures |
|---|---|---|---|
| `levels_test` | every built-in level played to the goal, every coin collected | 409 | 0 |
| `flow_test` | menu → level select → game → next level, editor ⇄ playtest | 35 | 0 |
| `round_wall_test` | round walls | 82 | 0 |
| `mechanics_test` | moving platforms, ice, honey, coins, double jump, compass, locks, spikes, one-way | 122 | 0 |
| `gravity_test` | gravity fields | 45 | 0 |
| `character_test` | Character screen | 13 | 0 |
| `store_test` | Store, Locker, level progress | 72 | 0 |
| `audio_test` | sounds and music | 23 | 0 |
| `wrap_collision_test` | round-wall collisions | 10 | 0 |
| `unroll_test` | flat round-wall view | 71 | 0 |
| `settings_test` | settings and rebinding | 28 | 0 |
| `editor_test` | editor clicks, drags, resizing, saving, undo, delete level (virtual display) | 92 | 0 |
| `fullscreen_test` | fullscreen in a real window, embedded-editor notice (virtual display) | 7 | 0 |
| **Total** | | **1009** | **0** |

`editor_test` and `fullscreen_test` need a window, so they ran under `xvfb-run` with the Compatibility renderer.
