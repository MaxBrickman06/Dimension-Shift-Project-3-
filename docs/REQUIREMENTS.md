# Dimension Shift: Requirements (final version)

**Version:** final, 4 Dec 2026 · **Author:** Max Brickman (MaxBrickman06) · **Course:** CS 3560, Fall 2026

This is the final requirements list for Dimension Shift. Requirements came from my prompts to the
coding agent (all in [`Prompts.txt`](../Prompts.txt)), my three design documents (mechanics ideas,
art design and the Character Customizer sketches), the architecture posting (Project 3.0a) and
playtester feedback ([`TESTING.md`](TESTING.md)). Each one has an ID, a priority, where it came
from, how it is checked, and its final status.

**Status:** ✅ Done · 🟡 Partly done · ❌ Dropped
**Priority (MoSCoW):** M = Must · S = Should · C = Could · W = Won't (this release)
**Verified by:** the automated test in `tests/` that checks it, a play-through, or both.

## 1. Purpose and scope

**Business goal.** Make a short, free puzzle platformer for my class whose one idea
(flatten a 3D world into 2D to get past things you can't pass in 3D) is taught level by level,
and that classmates can install and play without Godot.

**Users.**

- **Player:** a classmate or grader on a Windows or Mac computer, playing with keyboard and mouse or a gamepad.
- **Level designer:** a player (or me) building new levels in the game's own editor.

**Constraints.**

| ID | Constraint | Status |
|---|---|---|
| C-1 | One developer, one semester, no budget: free tools only | ✅ Godot 4.7 (MIT), NSIS, GitHub |
| C-2 | Godot 4.7 and GDScript from 22 Oct on | ✅ |
| C-3 | Every change pushed to GitHub, one commit per task, every prompt logged in `Prompts.txt` | ✅ |
| C-4 | `INSTALL.txt` explains install and uninstall; the `INSTALL` branch always has the current downloads | ✅ |

**Non-goals (won't this release).** Online play, accounts, a level-sharing server, mobile, and
any AI in the game itself.

## 2. Core gameplay

| ID | Requirement | Pri | Source | Verified by | Status |
|---|---|---|---|---|---|
| G-1 | The player moves (WASD/arrows/left stick), jumps (Space/A, higher when held) and orbits the camera with the mouse in 3D. | M | 22 Oct | `levels_test`, play | ✅ |
| G-2 | Pressing F (Tab, right-click, gamepad Y) flattens the world into a 2D side view along the camera's nearest axis, with an animated camera change; pressing it again returns to 3D. | M | 22 Oct | `mechanics_test`, `levels_test` | ✅ |
| G-3 | In 2D, depth is ignored: anything that lines up on screen can be stood on, and any wall that lines up blocks you. | M | 22 Oct | `levels_test` (levels 2-5 need it) | ✅ |
| G-4 | Flattening is refused if it would put the player inside something, with a message saying why. | M | 22 Oct | `mechanics_test` | ✅ |
| G-5 | Q / E rotate the 2D view a quarter turn without leaving 2D. | M | 30 Oct | `levels_test` (levels 7, 8) | ✅ |
| G-6 | Returning to 3D puts the player at the depth of the platform under them on screen, including in mid-air (playtester bug, 18 Nov). | M | 22 Oct, 18 Nov | `mechanics_test` regression | ✅ |
| G-7 | Touching the goal ends the level and shows coins collected / total, the clear time and whether it's a new best; Enter goes to the next level. | M | 22 Oct, 5 Nov, 2 Dec | `flow_test`, `store_test` | ✅ |
| G-8 | R restarts the level; falling off respawns at the start and keeps coins. | M | 22 Oct | `flow_test`, `mechanics_test` | ✅ |
| G-9 | Esc pauses, with a menu to resume, restart, open Settings, toggle fullscreen or go back to the level select. | S | 22 Oct | `flow_test` | ✅ |
| G-10 | A compass strip at the top centre shows the camera's heading: N/E/S/W with 8 ticks between each. Can be turned off. | S | mechanics doc, 5 Nov | `mechanics_test` | ✅ |
| G-11 | Fullscreen with F11 / Alt+Enter or a button, remembered between launches; a notice explains when it can't work (game embedded in the Godot editor). | S | 5 Nov | `fullscreen_test` | ✅ |

## 3. Level mechanics

| ID | Requirement | Pri | Source | Verified by | Status |
|---|---|---|---|---|---|
| M-1 | **Round walls:** F next to a cylinder flattens the player onto its curved surface and the camera goes round with them. | M | 5 Nov | `round_wall_test` | ✅ |
| M-1a | The goal and coins on a round wall only count when on the same side (bug found 6 Nov). | M | 6 Nov | `round_wall_test` | ✅ |
| M-1b | F attaches to the wall from anywhere along the connecting block, and walls behind the cylinder don't block it (18 Nov). | M | 18 Nov | `round_wall_test` | ✅ |
| M-1c | Blocks near a round wall are solid exactly where they appear (25 Nov). | M | 25 Nov | `wrap_collision_test` | ✅ |
| M-1d | The curved view unrolls into a flat 2D strip, and platforms at its edges fade instead of flickering. The curved view stays available in Settings. | S | 2 Dec | `unroll_test` | ✅ |
| M-1e | The camera sits **between the player and the wall** while wrapped, as in the original ask. | S | 5 Nov | — | ❌ Dropped: the camera stays outside the wall (Mario Odyssey style), because between them the wall fills the screen. I agreed when the agent proposed it. |
| M-2 | **Moving platforms** slide to an offset and back over a set time, carry the player in 3D, 2D and on round walls, and show a ghost of their end point in the editor. | M | 5 Nov | `mechanics_test` | ✅ |
| M-2a | Being crushed by a moving platform kills the player and restarts the level (bug found 5 Nov). | M | 5 Nov | `mechanics_test` | ✅ |
| M-3 | **Ice** is slippery and fast; **honey** slows the player and weakens jumps; both much stronger after 25 Nov feedback. | M | 5 Nov, 25 Nov | `mechanics_test` | ✅ |
| M-4 | **Coins:** 3 per level (5 in the last three), a HUD counter, counted once each. | M | 5 Nov, 2 Dec | `mechanics_test`, `store_test` | ✅ |
| M-5 | **Double jump power-up:** at most one per level, optional, lasts for the rest of the level. | M | mechanics doc | `mechanics_test` | ✅ |
| M-6 | **Camera lock fields:** a see-through box where F and Q/E don't work, with a red camera-and-padlock icon. | M | mechanics doc | `mechanics_test` | ✅ |
| M-7 | **Spikes:** pyramids in 3D, triangles in 2D, on floors, walls, ceilings and moving platforms; touching one restarts the level. | M | mechanics doc | `mechanics_test` | ✅ |
| M-7a | Spikes are **red**. | C | mechanics doc | — | 🟡 Changed: red at first, then grey steel with a shine, as the later art design doc asked. |
| M-8 | **One-way platforms:** jump up through them, solid on top, in 3D and 2D, striped like Minecraft's world border; a surface type in the editor. | M | mechanics doc | `mechanics_test` | ✅ |
| M-9 | **Gravity fields:** a box of arrows that turns gravity (up or any wall direction) in 3D and 2D; pulling into the screen in 2D makes a top-down view. Picked in the editor. | M | 25 Nov | `gravity_test` | ✅ |

## 4. Levels

| ID | Requirement | Pri | Source | Verified by | Status |
|---|---|---|---|---|---|
| L-1 | 3 levels that each show a different mechanic (first prototype). | M | 22 Oct | `levels_test` | ✅ |
| L-2 | 10 levels, each teaching one mechanic or building on one. | M | 30 Oct | `levels_test` | ✅ (levels 1-10) |
| L-3 | 10 more levels combining the newer mechanics. | M | 6 Nov | `levels_test` | ✅ (levels 15-24) |
| L-4 | 3 gravity field levels. | M | 25 Nov | `levels_test` | ✅ (levels 25-27) |
| L-5 | 3 final levels that use every mechanic, with 5 coins each. | M | 2 Dec | `levels_test` | ✅ (levels 28-30) |
| L-6 | Every built-in level can be finished and every coin reached. | M | (implied) | `levels_test` plays all 30 with simulated input | ✅ |
| L-7 | Tutorial levels can't skip the thing they teach (playtester, 18 Nov: levels 13 and 15). | S | 18 Nov | `levels_test`, play | ✅ |
| L-8 | Signs only in the first few levels and where a mechanic is introduced; flavour text allowed elsewhere. | S | 2 Dec | review of level files | ✅ |
| L-9 | Every level has a new name. | C | 2 Dec | level select | ✅ |
| L-10 | Double jumps on honey towers are possible with human timing, not only frame-perfect (level 21 was impossible, 2 Dec). | M | 2 Dec | `levels_test` jump-physics check | ✅ |

## 5. Menus, character and store

| ID | Requirement | Pri | Source | Verified by | Status |
|---|---|---|---|---|---|
| U-1 | Main menu with the title, Play, Character, Store, Settings and Quit, over a random level (never the same twice in a row) with a slowly sweeping camera. | M | mechanics doc | `flow_test` | ✅ |
| U-2 | Level select with a card per level: number, name, 3D thumbnail, Play and Edit. | M | 22 Oct | `flow_test` | ✅ |
| U-3 | Each card shows a checkmark once cleared, coins found and the best time. | S | 2 Dec | `store_test` | ✅ |
| U-4 | Levels unlock one at a time. | C | Project 3.2 plan | — | ❌ Dropped: I chose to keep every level open so graders and playtesters can jump to any mechanic. |
| U-5 | Settings: separate music and SFX volume sliders, compass on/off (default on), flat round walls on/off, fullscreen; saved at once. | M | mechanics doc | `settings_test` | ✅ |
| U-6 | Settings shows every control and lets the player rebind any keyboard/mouse input. | M | mechanics doc | `settings_test` | 🟡 Keyboard and mouse buttons rebind (3 slots each); gamepad buttons, mouse orbit and Esc are fixed. |
| U-7 | Character screen (above Settings): a face of up to 3 characters that can be turned 90°, and a body colour; shown in every level. | M | art design doc | `character_test` | ✅ |
| U-8 | Store that sells hats, masks and outfits for coins; it only buys. | M | 2 Dec | `store_test` | ✅ |
| U-9 | Locker (hanger button on the Character screen): wear one hat, one mask and one outfit, recolour them; a mask replaces the face and locks the face editor. | M | Customizer design doc | `store_test` | ✅ |
| U-10 | Store items as first asked: Mario hat, Superman outfit, Spider-Man mask, Majora's Mask, Batman mask. | C | 2 Dec | — | ❌ Dropped: these are other companies' characters. The agent swapped in original items, and my Customizer design doc then set the final list (cape, domino and carnival masks, etc.). |

## 6. Level editor

| ID | Requirement | Pri | Source | Verified by | Status |
|---|---|---|---|---|---|
| E-1 | In-game editor: add, select, drag, resize, copy and delete platforms and every other level object from one "+ Add" menu; edit exact values in an inspector. | M | 22 Oct, 5 Nov | `editor_test` | ✅ |
| E-2 | 2D N/S and 2D E/W preview views that show the level exactly as the player sees it in 2D. | M | 22 Oct | `editor_test` | ✅ |
| E-3 | Playtest including unsaved changes, then return to the editor. | M | 22 Oct | `flow_test` | ✅ |
| E-4 | Save, name and create new levels; a Delete level button that asks first. | M | 22 Oct, 5 Nov | `editor_test` | ✅ |
| E-5 | Drag along Y when the camera allows; Ctrl moves along the camera axis, Shift locks to one axis. | S | 6 Nov | `editor_test` | ✅ |
| E-6 | Ctrl+Z undo and Ctrl+Y redo for every edit. | S | 6 Nov | `editor_test` | ✅ |
| E-7 | Platform materials (grass, metal, brick) with colours picked in the editor. | S | art design doc | `mechanics_test`, screenshots | ✅ |
| E-8 | In an installed build, built-in levels can be deleted. | C | (implied by E-4) | — | 🟡 Edits to built-in levels are saved as copies in the user folder; deleting a built-in level only works from the Godot project. |

## 7. Art and sound

| ID | Requirement | Pri | Source | Verified by | Status |
|---|---|---|---|---|---|
| A-1 | Art from the art design doc: grass/metal/brick platforms, textured ice and honey, steel spikes, gold coins, blue sky with clouds and a sun, red heat-haze camera lock fields. | S | 25 Nov | screenshots, `unroll_test` (shaders) | ✅ |
| A-2 | Sound effects for wind, jumps, deaths, falling, spikes, moving platforms, fields, coins, power-ups, goal, ice and honey, all on the SFX volume slider. | S | 25 Nov | `audio_test` | ✅ |
| A-3 | Free-to-use music, credited properly. | C | 25 Nov | `audio_test` | 🟡 Changed: original music generated in code (`tools/make_sounds.py`), so there is nothing to license; credited in the README. |

## 8. Distribution and quality

| ID | Requirement | Pri | Source | Verified by | Status |
|---|---|---|---|---|---|
| D-1 | A Windows installer: no admin rights, desktop icon, Start menu entry, works without Godot, and uninstalls from Windows Settings. | M | 10 Nov | install on Windows (video) | ✅ |
| D-2 | A Mac version (playtester request). | S | 18 Nov | install guide; not tested on a Mac by me | 🟡 Built as a universal app, but unsigned/not notarized, so the first launch needs "Open Anyway". |
| D-3 | Downloads on the GitHub `INSTALL` branch, linked from `INSTALL.txt`, always the current version. | M | 25 Nov | links checked 4 Dec | ✅ |
| D-4 | Web (HTML5) build for demos, hosted on itch.io (architecture plan, 27 Oct). | C | 3.0a | — | ❌ Dropped: the installers covered sharing, and the web build would limit saving edited levels. |
| D-5 | Automated tests in CI (GitHub Actions) (architecture plan). | C | 3.0a | — | 🟡 Tests run headless with one command each, but no CI workflow was set up. |
| D-6 | Smooth frame rate: per-frame work cut where measured (2 Dec). | S | 2 Dec | profiling before/after | ✅ |
| N-1 | Each level's thumbnail is drawn once, not every frame. | S | 2 Dec | profiling before/after | ✅ |

## 9. Summary

| | Count |
|---|---|
| Done ✅ | 59 (incl. the 4 constraints) |
| Partly done / changed 🟡 | 6 |
| Dropped ❌ | 4 |

The dropped and changed items were all decided on purpose: two for copyright reasons (U-10,
A-3), two because a later design doc replaced them (M-7a, M-1e), and the rest to keep the
semester's scope on gameplay rather than distribution extras (U-4, D-4, D-5).
