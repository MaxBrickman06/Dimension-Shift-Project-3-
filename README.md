# Dimension Shift

A platformer where you flatten the world between 3D and 2D to get across gaps.
Built in **Godot 4.7**. Open `project.godot`, then press F5: the game starts at the main menu.

| | |
|---|---|
| **Download (Windows / Mac)** | [`INSTALL` branch](https://github.com/MaxBrickman06/Dimension-Shift-Project-3-/tree/INSTALL): [Windows zip](https://github.com/MaxBrickman06/Dimension-Shift-Project-3-/raw/INSTALL/DimensionShift_Windows.zip) · [Mac zip](https://github.com/MaxBrickman06/Dimension-Shift-Project-3-/raw/INSTALL/DimensionShift_Mac.zip) · step-by-step: [`INSTALL.txt`](INSTALL.txt) |
| **Repository** | https://github.com/MaxBrickman06/Dimension-Shift-Project-3- |
| **Demo video** | https://youtu.be/KU9zh3JzCi0 |
| **Requirements** | [`docs/REQUIREMENTS.md`](docs/REQUIREMENTS.md) (final, with status) |
| **Scenarios** | [`docs/SCENARIOS.md`](docs/SCENARIOS.md) (with screenshots) |
| **Testing and feedback** | [`docs/TESTING.md`](docs/TESTING.md) |
| **LLM reflection** | [`docs/LLM_REFLECTION.md`](docs/LLM_REFLECTION.md) |
| **Every prompt used** | [`Prompts.txt`](Prompts.txt) |

## What it does

Dimension Shift is a single-player puzzle platformer for Windows and Mac. The world is 3D, but at any
moment the player can press **F** to flatten it into a 2D side view. In 2D, depth disappears: a platform
far behind you that *lines up on screen* can be stood on, and a wall anywhere along your line of sight
blocks you. Each of the 30 levels teaches or combines a mechanic built on that idea: rotating the 2D
view, round walls that unroll into a flat strip, moving platforms, ice, honey, spikes, one-way planks,
camera lock fields, a double jump and gravity fields (including a top-down 2D view).

Around the levels: a main menu over a live level, a level select that tracks checkmarks, coins and best
times, a **Character** screen (a text face and a colour), a **Store** and **Locker** where coins buy and
equip hats, masks and outfits, **Settings** with volumes and key rebinding, original sound and music, and
a full **in-game level editor** with 2D previews and playtesting.

## Status (4 Dec 2026)

**Works:** everything listed above. All 30 built-in levels are checked solvable (every coin included) by an
automated play-through, and the headless test suites pass (see [`docs/TESTING.md`](docs/TESTING.md)).
The Windows installer and the Mac app are built from the current code.

**Does not / not done:**

- No web or mobile version, and no continuous integration (planned in the architecture, then dropped).
- Gamepad buttons, mouse camera orbit and Esc can't be rebound (keyboard and mouse buttons can).
- In an installed build, built-in levels can be edited (saved as your own copy) but not deleted.

**Known issues:**

- Windows SmartScreen and macOS Gatekeeper warn on first launch, because the game isn't signed by a paid
  publisher / notarized by Apple. `INSTALL.txt` explains how to open it anyway.
- The Mac app hasn't been tested on a real Mac by me. (A classmate played on a Mac by running the game's `.pck` before the Mac app existed.)
- Uninstalling doesn't remove saved progress, coins and edited levels (kept in
  `%APPDATA%\Godot\app_userdata\Dimension Shift` on Windows,
  `~/Library/Application Support/Godot/app_userdata/Dimension Shift` on Mac). Delete that folder to start fresh.
- Running inside the Godot editor's embedded Game tab can't go fullscreen (the game shows a notice).

## How to build and run

**Play it (no Godot needed):** follow [`INSTALL.txt`](INSTALL.txt). In short: download the Windows or Mac zip
from the `INSTALL` branch, unzip, run `DimensionShift_Setup.exe` (Windows) or drag the app to Applications (Mac).

**Run from source:**

1. Install [Godot 4.7](https://godotengine.org/download) (standard build, not .NET).
2. Clone this repo: `git clone https://github.com/MaxBrickman06/Dimension-Shift-Project-3-.git`
3. Open Godot, **Import**, pick `project.godot`, then press **F5**.

**Run the tests:** `godot --headless -s res://tests/levels_test.gd` (and the other suites listed under
[Testing](#testing)).

**Build the downloads:** `GODOT=/path/to/godot-4.7 installer/build_installer.sh` (Windows, needs NSIS) and
`installer/build_mac.sh` (Mac), then `installer/publish_install_branch.sh`. Details under
[Sharing the game](#sharing-the-game-windows-installer-and-mac-app).

## External code and data

| What | Used for | Link / licence |
|---|---|---|
| Godot Engine 4.7 | Game engine, editor, export templates | https://godotengine.org · MIT licence |
| NSIS (Nullsoft Scriptable Install System) | The Windows installer (`installer/DimensionShift.nsi`) | https://nsis.sourceforge.io · zlib licence |
| NumPy, SciPy | Synthesising the sounds and music (`tools/make_sounds.py`, dev only) | https://numpy.org · https://scipy.org · BSD |
| FFmpeg | Encoding the generated sounds to `.ogg` (dev only) | https://ffmpeg.org · LGPL/GPL |

No borrowed code, assets, datasets or APIs: every script, shader, level, icon, sound and the music
were written for this project (the sounds and music are generated by code, see
[Sounds and music](#sounds-and-music)). The game uses Godot's built-in default font.

## How LLMs were used

The code was written by **Claude** (Anthropic's Claude Opus, as a coding agent in Claude Code) from my
prompts and design documents; I made the design decisions, play-tested every change and wrote none of the
code by hand. Claude also wrote the tests, the installer scripts, the sound generator and most of the
documentation, including this README. Commits it made carry a `Co-Authored-By: Claude` line, and every
prompt is in [`Prompts.txt`](Prompts.txt). What worked, what it got wrong and how I found out are in
[`docs/LLM_REFLECTION.md`](docs/LLM_REFLECTION.md).

## Levels

Each level introduces one idea, and later levels build on earlier ones. Levels 15 and up mix
the newer mechanics (round walls, moving platforms, ice, honey, one-way planks, spikes, camera
locks and the double jump) with the 2D tricks from the first ten. Levels 25 to 27 introduce gravity
fields: in 3D (ceilings and walls), in a 2D side view, and top-down 2D.

| # | Name | Teaches |
|---|---|---|
| 1 | Starting Line | Moving, jumping and the camera, all in plain 3D |
| 2 | Paper Thin | F flattens the world: a gap far too wide in 3D closes in 2D |
| 3 | Hidden Staircase | Platforms scattered in depth line up into a staircase; F again returns to 3D |
| 4 | Brick by Brick | In 2D a wall blocks you across all of depth, so step back into 3D and walk around it |
| 5 | Columns | Walls work both ways: distant pillars become ledges in 2D (plus two walls to get around) |
| 6 | Point of View | The 2D view faces wherever the camera faces: turn first, then flatten |
| 7 | Quarter Turn | Q / E rotate the view while staying in 2D, crossing gaps that close from different sides |
| 8 | Slip Through | Rotating to look from the side slips you past a wall without leaving 2D |
| 9 | Mid-Air Fold | You can't flatten into something, so jump and flatten in mid-air to land on top of it |
| 10 | Crossroads | Everything at once: mid-air flatten, a wall, rotating, and stairs |
| 11 | Lighthouse | F next to a round wall wraps you onto its curved surface; floating blocks line up into stairs around it. The start platform runs right under the wall, so there are no gaps beside it to fall into |
| 12 | Ferry | Moving platforms: ride a shuttle across a gap far too wide to jump, then a lift up to the goal |
| 13 | Frostbite | Ice keeps you sliding: ease off early on an L-shaped ice bridge, then jump the gap at the end. A tall pillar in the corner of the L blocks every 2D shortcut, so it has to be done on foot |
| 14 | Sticky Situation | Honey is too sticky to jump up the step at its end, so flatten and hop across distant blocks instead |
| 15 | Briar Patch | Spikes + 2D + one-way planks: cross a spike bed on distant stones (in 2D, spikes anywhere in line hurt too), then climb a stack of one-way planks by standing under each and jumping up through it, since the goal block is too high to jump |
| 16 | Red Tape | Camera locks + moving platforms: flatten before the red lock box, ride a shuttle far back in depth across in 2D, then step back into 3D to get round a wall |
| 17 | Updraft | Double jump + honey + spikes: flatten to line up with a power-up far back in depth, then double jump off honey (which doesn't weaken the second jump) and over a spiked pit |
| 18 | Icicle Spire | Round wall + ice + spikes: wrap onto a tall tower and climb a spiral of far-off ledges, some icy, with spikes under the gaps |
| 19 | Elevator Pitch | Lift + one-way plank + spikes: ride a lift up through a one-way plank and step off before the ceiling spikes, then cross in 2D |
| 20 | Black Ice | Ice + camera locks + rotate + spikes: slide to a stop in the one unlocked gap on an ice runway, turn the view there, and follow the path that lines up |
| 21 | Beehive | Round wall + honey + double jump + one-way: every step up the tower needs a double jump, honey ledges included, and one ledge is a one-way plank you jump up through |
| 22 | Merry-Go-Round | Round wall + moving platforms + spikes: on the wall, a shuttle swings you round the tower and a lift carries you up, over spikes the whole way |
| 23 | Crusher Alley | Moving spikes + camera lock + double jump: in a locked 2D corridor, dash under spiked crushers far back in depth, then double jump a spiked pit |
| 24 | Summit | Everything: an ice slide, a tower climb (double jump, honey, one-way) and a jump over its top, then a 2D run with a shuttle through a camera lock, over spikes, up a one-way plank |
| 25 | Ceiling Walk | Gravity fields: jump up into a purple field that pulls up, walk along the ceiling (jumping now goes "down", over ceiling spikes), then walk out of the field's end and drop onto a landing far too high to jump to |
| 26 | Wall Run | A field pulling north lets you walk up a wall; step off its side onto a high ledge. Then flatten: a field far back in depth pulls east, so jump into it and fall sideways across a pit (walking in drops you onto spikes) into a backstop |
| 27 | Overhead | In 2D, a field far back pulls into the screen, so 2D turns top-down: weave up a maze of side-on bars and past spikes, then walk out of its right side and drop onto the goal |
| 28 | Fault Lines | Every mechanic, 5 coins: slide the ice, flatten in mid-air onto a bar far behind, get round a wall in 3D, ride a shuttle under a camera lock, grab the double jump far behind a honey strip and leap a spiked pit, climb a round wall (metal, a one-way plank) and jump over its top, turn the view for a block that only lines up from the side, then walk a ceiling over spikes in a field that pulls up |
| 29 | Kaleidoscope | Every mechanic, 5 coins: walk up a wall in a field, fling sideways across a spiked pit in 2D, walk round a backstop wall, stop on ice between two camera locks and turn the view, climb a round wall (the double jump on it, honey, a one-way plank), flatten in mid-air from its top onto a bar, then ride a lift up through a one-way plank and off before the spikes |
| 30 | Dimension Shift | The finale, every mechanic, 5 coins: a round wall from the start (the double jump on it, ice, honey), a top-down maze with spikes inside a field far back, a shuttle under a camera lock and a wall to walk round, a mid-air flatten onto a bar, a stack of one-way planks, and a block that only lines up once you turn the view |

Signs (floating text) only teach: the tutorial levels 1-5 explain the controls and flattening, and after that a
level has a sign only when it introduces something new (6 and 7 the camera and rotating, 9 mid-air flattening, 11
round walls, 12 moving platforms, 13 ice, 14 honey, 15 spikes and one-way planks, 16 camera locks, 17 the double
jump, 25 gravity fields, 27 the top-down 2D view), saying what it does rather than how to beat the level. A few
other levels have a line of flavor text (10, 21, 23, 24, and one each for the last three) and the rest have none.
The last three levels (28-30) use every mechanic and have five coins each instead of three.

`tests/levels_test.gd` plays through every built-in level with simulated input, so each one is known to be solvable,
and checks that its route picks up every coin. On the double-jump towers (levels 21 and 24) it also works out from the
jump physics that each step up can be cleared with a double jump pressed a little before the top of the first jump, the
way a person times it; the bot itself jumps frame-perfectly, so on its own it would pass steps nobody could make.

## Coins

- **Every level has 3 coins** (5 in the last three levels; spinning gold discs with a raised rim, an inner ring and a
  diamond in the middle). Touch one to collect it. Like the goal, in 2D a coin only has to
  line up with you on screen, and on a round wall only its angle and height count.
- **The counter** in the top right shows `Coins  collected / total` while you play (hidden in a
  level with no coins).
- **When you finish**, the level-complete screen shows `Coins: collected / total`.
- **Falling** and respawning keeps the coins you have; **restarting** (R) starts the count over.
- **In the editor**, **+ Add ▸ Coin** adds one; move, copy and delete it like anything else.
- The built-in levels' coins were placed along each level's tested route (a quarter, half and
  three quarters of the way), so every coin is known to be reachable. To redo that after changing
  a level: `godot --headless -s res://tests/levels_test.gd -- --record-coins`.
- **Coins buy things in the Store** (see Store and Locker below). Each coin counts once, the first time you
  collect it, so replaying a level can't farm them; coins collected while playtesting in the
  editor don't count.

## Double jump power-up

- **A glowing cyan orb with two up-arrows.** Touch it to pick it up; like coins, in 2D it only
  has to line up with you on screen.
- **For the rest of the level** you can press jump once more in mid-air. The extra jump is full
  strength (honey doesn't weaken it) and comes back each time you land. A cyan ring puffs out
  under you when you use it, and the HUD shows a **Double jump** badge under the coin counter.
- **Falling** and respawning keeps it; **restarting** (R) or being squished takes it away.
- **In the editor**, **+ Add ▸ Double jump power-up** adds it. A level can have at most one
  (adding another selects the existing one), and it's optional.

## Spikes

- **Spikes kill you** (grey steel points, each with a white shine streak) when you touch them: you pop, turn red, "Ouch! Spikes!" shows and the
  level restarts, the same as being squished (coins and the double jump start over).
- **They're pyramids in 3D and triangles in 2D** (a pyramid seen from the side). A strip of
  spikes fills a box with a grid of pyramids about 0.5 wide that all point the same way: **up**
  (floors), **down** (ceilings, undersides) or **north / south / east / west** (walls). The
  box's size along that direction is how tall they are.
- **They follow the 2D rules:** in 2D, spikes anywhere along the depth axis kill you once they
  line up on screen; on a round wall, spikes lined up with the wall (same angle and height) do.
  On a round wall a strip counts as its whole box.
- **They're never solid.** You don't stand on spikes, and they don't stop you flattening (which
  can line you up with them).
- **On moving platforms:** spikes whose base touches a moving platform's face (top, underside or
  a side) are attached to it during play and ride along.
- **In the editor**, **+ Add ▸ Spikes** adds a strip; set **Size** and which way they **Point**
  in the inspector.

## Camera lock fields

- **A see-through red box with no collision.** Everything seen through it is tinted red and
  ripples like the heat shimmer above a fire (`shaders/heat_haze.gdshader`). While you're inside one, the camera is locked:
  F can't switch between 3D and 2D, and in 2D Q / E can't rotate the view (in 3D you can still
  orbit the camera). A red camera-and-padlock icon appears under the compass, saying which view
  you're locked to, and trying to switch or rotate explains why nothing happens.
- **"Inside" follows the usual rules:** in 3D the middle of your body must be in the box; in 2D
  it only has to line up on screen; on a round wall only the angle around the wall and the
  height count. While wrapped onto a round wall inside a field you also stay on the wall: no
  popping over its top or dropping off its bottom into 3D.
- **In the editor**, **+ Add ▸ Camera lock field** adds one; set its size in the inspector.
  Clicks go through a field to whatever is behind it, so click an empty part of it to select it.

## Gravity fields

- **A see-through purple box full of drifting arrows**, like the gravity fields in Mario Galaxy.
  While you're inside one, gravity pulls the way the arrows point instead of straight down:
  **up** to walk on ceilings, or **north / south / east / west** to walk on walls. Leave every
  field and gravity goes back to normal. No collision.
- **Your body turns round its middle** so your feet point the new way, and keeps its speed, so you
  can jump into a field and fall onto a wall. Jumping always goes "up" (away from whatever you
  stand on), and forward / back / left / right are along that surface.
- **In 3D the camera swings round with gravity** and stays behind you. Under turned gravity it
  also moves in when a wall or the old floor is between it and you (under normal gravity it
  works exactly as before).
- **"Inside" follows the usual rules:** in 3D the middle of your body must be in the box; in 2D it
  only has to line up on screen (like camera locks). Where fields overlap, the **smallest** one
  wins, so a small field can carve an exception out of a big one.
- **In 2D, arrows along the screen** (down, up, or across) just turn the side view: the picture
  rolls so the new "down" is the bottom of the screen, and you run along walls or ceilings.
- **In 2D, arrows into (or out of) the screen** pull you "into the back wall": the 2D view
  becomes a **top-down game**. The picture doesn't move, but now nothing pulls you around the
  screen, so you walk freely up, down, left and right. Platforms and walls seen side-on are the
  walls of a maze, the empty background is the ground, and there's no jumping. The HUD says
  **2D · top-down**; Q / E spin the top-down picture. Walk out of the field and normal gravity
  drops you again. Arrows into the screen show as round targets (an arrow seen end-on).
- **F under turned gravity** flattens to the side view the camera is nearest to. When gravity
  points sideways and the camera looks along the wall you stand on (that is, along world up or
  down, which no 2D view can look along), F takes the nearest side view that works instead, with
  your wall as the floor. Q / E are refused if turning would look along world up / down.
- **Coming back to 3D from top-down** keeps you where you were on screen; gravity (still into the
  screen while you're in the field) then carries you that way in 3D until you leave the field.
- **Falling the wrong way:** in a level with gravity fields, getting far outside the level in any
  direction (30 units past everything in it) counts as falling off, the same as falling off the
  bottom.
- **Limits:** round walls only wrap you under normal gravity, and fields do nothing while you're
  wrapped. One-way planks are only ever solid from above (in world terms), whichever way gravity
  points. Spikes, coins, the goal and the double jump work the same as always.

## Compass

A strip at the top center of the screen shows which way the camera faces, like the one in
Fortnite. The direction you face sits under the yellow marker in the middle and the strip scrolls
as the view turns. N (in red-orange), E, S and W are labeled, with 8 plain tick marks between each
pair (one every 10°); the ends of the strip fade out. It follows the camera in 3D, in 2D, during
the flatten animation and while orbiting a round wall. North is -Z (the same N the editor shows).

## Controls

| Action | Keyboard / mouse | Gamepad |
|---|---|---|
| Move | WASD / arrow keys | Left stick |
| Jump | Space | A |
| Switch 2D ⇄ 3D | F, Tab or right-click | Y |
| Rotate the 2D view | Q / E | LB / RB |
| Orbit camera (3D) | Mouse | Right stick |
| Restart | R | Back |
| Next level (after finishing) | Enter | Start |
| Pause menu | Esc | |
| Fullscreen on/off | F11 or Alt+Enter (any screen), or the button in the menus | |

Every keyboard and mouse control above can be changed in **Settings ▸ Controls** (gamepad
buttons, mouse orbiting and Esc are fixed). The controls reminder at the bottom of the screen
always shows the current keys.

## Character

**Character** (main menu, above Settings) sets how the player looks, like the face customiser in
Landfall's Content Warning. The player is a body with a round head, and the face is text on the
front of the head.

- **Face:** type up to 3 characters (default `XD`). **↻** turns it a quarter turn clockwise each
  press, so `XD` or `:)` turned once reads as a sideways face.
- **Color:** pick one of the ready-made colours or any colour with the picker. The face text is
  dark, or light on a dark body so it can always be read.
- A live preview turns gently from side to side. **Reset to default** puts back `XD`, turned once,
  in orange. Everything is saved straight away (in `user://settings.cfg`, section `character`)
  and used in every level.

## Settings

Open **Settings** from the main menu or the pause menu (Esc). Everything is saved as soon as it changes (in
`user://settings.cfg`, together with fullscreen).

- **General:** **Music** and **Sound effects** volume sliders, and on/off toggles for the
  **Compass** (on by default), **Flat round walls** (on by default: on a round wall the view
  unrolls the wall into a flat strip; off, it curves around it, see Round walls) and
  **Fullscreen**. The volumes drive two audio buses, `Music` and
  `SFX` (created at startup if the project doesn't define them). Every sound effect plays on
  `SFX` and the music on `Music` (see Sounds and music).
- **Controls:** every control with its keys, mouse buttons and gamepad buttons. Each action has
  three key slots. Click one, then press the new key or mouse button: **Esc** cancels,
  **Delete / Backspace** clears the slot, and clicking with the left button cancels (it runs the
  menus, so it can't be bound). A key that another action already uses moves to the new action,
  and the message under the list says which action lost it. **Reset controls to default** puts
  every key back. Tutorial signs in the built-in levels are plain text, so they still name the
  default keys.

## Store and Locker

Designed from the author's Character Customizer design doc (hand-drawn sketches).

**Store** (main menu, between Character and Settings) only sells. It's drawn as a storefront: a
red-and-white striped awning, a **Store** sign, and a two-row grid of item cards (a picture of the
item on a plain grey figure, its name and its price) that scrolls sideways with **◀ ▶** arrows or
the scroll bar. Click a card you can afford to buy it; cards you own say **Owned**.

**Locker** (Character screen, **hanger** button) is where you wear what you bought. It shows three
slots, **Hat**, **Mask** and **Outfit**, each with a picture of what's worn (or **None**). Pick a
slot to choose from the items you own for it (or **None**), and to recolour what's worn there.
One item per slot, so a hat, a mask and an outfit can be worn together.

| Item | Slot | Cost | Customize |
|---|---|---|---|
| Winter hat | Hat | 5 | Hat and trim colours |
| Top hat | Hat | 8 | Band colour |
| Viking helm | Hat | 8 | Trim colour |
| Cowboy hat | Hat | 5 | - |
| Ball cap | Hat | 3 | Colour |
| Letter cap | Hat | 6 | Colour and the letter on its badge |
| Ninja mask | Mask | 6 | Band colour; the eye slit shows your body colour |
| Domino mask | Mask | 10 | Colour |
| Carnival mask | Mask | 10 | Colour |
| Tie | Outfit | 4 | Colour |
| Bow tie | Outfit | 3 | Colour |
| Suit | Outfit | 8 | Jacket, shirt and tie colours |
| Cape | Outfit | 6 | Colour |

Everything together costs 82 of the game's 96 coins. A mask replaces the face, and while one is
on the Character screen's face controls are locked ("take it off in the Locker to make a face").
Coins found, coins spent, items owned, items worn, item colours and the cap's letter are saved in
`user://settings.cfg` (section `store`). The items are built from simple shapes in
`scripts/outfits.gd`; hats sit with their rim at y 1.4 or higher so the face text never pokes
through them.

## Main menu

The game opens on the main menu: the title, **Play** (to the level select), **Character**,
**Store**, **Settings** and **Quit**. Behind it one of the levels is built and running (moving platforms move), picked at
random and never the same one twice in a row, even across launches. The camera sweeps slowly back
and forth along the level's long side, a little above it and looking slightly up so the sky
fills the frame, like the Minecraft Bedrock Edition title screen. The level's number and name
are shown at the bottom left. **Settings** opens over the moving background.

## Level select and editor

The level select (**Play** on the main menu) shows a card for each level with its number, name and a 3D thumbnail (drawn once when the screen opens).
Each card also shows your progress: a green **checkmark** once you've cleared the level, how many of its coins
you've found (`Coins 2 / 3`) and your **best clear time** (`Best 1:05.25`), or "Not cleared yet". The clock
runs from the start of an attempt to the goal: it stops while paused, keeps going when you fall and respawn,
and starts over when you restart (R). The level-complete banner shows the time and whether it's a new best.
Best times are saved in `user://settings.cfg` (section `progress`); playtests in the editor don't count.
**Play** starts it; **Edit** opens it in the in-game level editor; **+ New level** starts a fresh one.
**← Menu** (or Esc) goes back to the main menu.
**Fullscreen** (bottom right) switches to borderless fullscreen; the choice is remembered.
Fullscreen only works when the game has its own window. If you run it from the Godot editor with
the Game tab's **Embed Game on Next Play** option on, the game is a panel inside the editor, so a
notice explains how to switch that off instead.

In the editor:

- **Adding things:** everything is in the **+ Add ▾** menu: platforms, round walls, coins, the
  double jump power-up, spikes, camera lock fields, gravity fields and signs.
- **Gravity fields:** **+ Add ▸ Gravity field** adds one (pulling up to start with). Pick which
  way gravity pulls inside it from the **Gravity** list in the inspector (Down, Up, North, South,
  East, West; the arrows turn to match) and set its **Size**. Like camera locks, clicks go
  through it to whatever is inside, and Copy keeps its direction. Use the **2D N/S** and **2D E/W**
  views to check which fields pull into the screen (top-down) from each side.
- **Coins:** **+ Add ▸ Coin** adds a collectable coin.
- **Round walls:** **+ Add ▸ Round wall** adds a tower. Set its radius (R) and height (H) in the
  inspector.
- **Delete level:** the red **Delete level** button removes the level's file after asking. (In an
  exported build, built-in levels can only be deleted from the Godot project.)
- **Select and move:** click a platform, round wall, sign, the spawn point (orange ghost) or the goal, then
  drag it. Which way a plain drag goes depends on the camera: looking down at the level it
  slides across the floor (X/Z); with the camera level (looking across, less than 30° down) it
  moves up/down and sideways (Y plus X or Z), and in the 2D views it moves in the view's plane.
  Hold **Ctrl** to move along the axis pointing at the camera instead (up/down when looking
  down, depth in the 2D views; for a line seen end-on, move the mouse up to push it away), and
  **Shift** to keep only the axis that has moved the most. Both work mid-drag. A toast shows
  the axes being moved. Arrow keys and PgUp/PgDn nudge it.
- **Undo / redo:** **Ctrl+Z** undoes the last change (adding, deleting, moving, any inspector
  edit, the level name); **Ctrl+Y** or **Ctrl+Shift+Z** redoes it. A whole drag, or several quick
  edits to the same box, is one step. The history survives a playtest, and undoing back to the
  saved version shows "Saved" again.
- **Exact values:** set position, size, color, sign text and starting camera direction in the
  inspector on the right. Everything snaps to a 0.5-unit grid.
- **Views:** **2D N/S** and **2D E/W** show the level flattened exactly as the player sees it.
  This is the easiest way to line up gaps and stairs.
- **Camera:** right-drag to orbit, middle-drag to pan, wheel to zoom, WASD to move.
- **▶ Play** playtests the level, unsaved changes included. Leaving the playtest returns to the
  editor.
- **Saving:** when you run the game from the Godot editor, saving writes straight into
  `levels/`, so your edits become part of the project. In an exported build, saves go to the
  user data folder and override the built-in copy.

## How the dimension switch works

- **It's always a 3D world.** "2D" is the same level seen through an orthographic camera
  looking straight along one axis (north/east/south/west).
- **In 2D, depth doesn't exist.** Every platform has an extra collision box stretched endlessly
  along each depth axis, so anything that lines up on screen can be stood on, and any wall that
  lines up on screen blocks you.
- **Flattening snaps to the nearest side.** It's refused if you'd end up inside something.
- **Coming back to 3D** moves you onto the platform you were standing on. In mid-air, you're
  moved onto the depth of whatever you're above on screen (the highest platform under your feet,
  or the one you just jumped from if several line up), so jumping off a far-back platform and
  unflattening keeps you over it. With nothing below, you come back at the depth of the last
  platform you stood on. Either way, if that spot is inside something you're moved to the
  nearest free one.

## Moving platforms

- **Set "Moves by"** on a platform in the editor to make it slide from where it is to that offset
  and back, easing in and out at the ends. **Time** is how many seconds one way takes.
- **They carry you** in 3D, in 2D (even through the flatten animation) and around a round wall.
- **They can squish you.** If a moving platform pushes into you (say it comes down on you while
  you stand underneath, or lines up with you and comes down once you flatten), you're squished
  and the level restarts after a moment. Riding one, or brushing its side, never counts.
- **In 2D, depth still exists:** a platform sliding toward or away from the camera looks still,
  but leaving 2D puts you onto it wherever it has got to.
- **In the editor** they stay put and show a see-through copy at the far end of their path.

## Sounds and music

Every sound, and the music, is original, made from scratch for Dimension Shift by
`tools/make_sounds.py` (sine waves, noise, filters and a plucked-string model; nothing recorded
or downloaded), so there's nothing to credit to anyone else or license. Rebuild them with `python3 tools/make_sounds.py` (needs numpy, scipy and ffmpeg).
They're played by the `Sfx` autoload (`scripts/sfx.gd`).

- **Ambient:** soft gusting wind, all the time, on every screen.
- **You:** a jump, a brighter whoosh for the double jump, a landing thump (louder the harder you
  land), a swoosh when switching between 3D and 2D.
- **Surfaces:** a hiss while sliding on ice (louder and higher the faster you slide); squelches
  while moving on honey and a stretchy "schlorp" when jumping off it.
- **The level:** moving platforms hum (positional: louder up close); a deep whoom going into a
  gravity field (lower and quieter back out); a latch clunk going into a camera lock field.
- **Pickups:** a two-note ding for coins, a rising arpeggio for the double jump power-up, a
  little fanfare at the goal.
- **Ouch:** a splat when squished, a metallic stab when impaled on spikes, a falling whistle when
  you fall out of the world.
- **Volume:** every sound plays on the `SFX` bus, so **Settings ▸ Sound effects** controls all
  of them (positional ones included).
- **Music:** "Floating Islands", a calm 25-second loop (C, G, Am, F at 76 BPM: soft pads, a
  plucked arpeggio and a sparse bell tune), composed in code for this game. It plays on every
  screen on the `Music` bus, quietly under the sound effects, so **Settings ▸ Music** sets its
  volume (0 turns it off).

**Credits:** sound effects and music "Floating Islands" were made for Dimension Shift with
`tools/make_sounds.py`. No third-party audio is used.

## Platform materials

A normal platform's **Material** is just how it looks (see `shaders/platform_material.gdshader`);
pick it in the editor. Special surfaces (ice, honey, one way) keep their own look.

- **Grass** (the default for new platforms): a grass layer with a zig-zag edge over dirt with
  pebbles. Pick the **Grass** and **Dirt** colours separately. Grass tufts and flowers are
  scattered over the top automatically (the same ones every time for the same platform).
- **Metal**: a beam with solid flanges and diagonal truss bracing on its sides and riveted
  plates on top; pick its colour.
- **Brick**: staggered bricks of slightly varied colour (with the odd dark or pale one), vines
  hanging down the sides and moss on top; pick its colour.
- **Plain**: a flat colour, the original look. Older level files without a material load as plain.
- **The built-in levels** use grass for most platforms (green for the start, golden grass for the
  goal), brick for walls and pillars (tinted toward their old colours), and metal beams for moving
  platforms, thin planks and long narrow bridges (in their old colours).

## Surfaces

Pick a platform's **Surface** in the editor. Special surfaces have a fixed look so they're easy to
spot, and they work the same in 3D, in 2D and on round walls.

- **Ice** (pale blue and glossy, covered in white scratches and little frozen bubbles): almost
  no grip. Speeding up and slowing down take 25 times as long, so you can barely steer and slide
  a long way after letting go (about 15 units from full speed), but your top speed on ice is
  25% higher. Get onto ice slowly if you need to stop somewhere. Control in mid-air is normal.
- **Honey** (glowing amber with bubbles, darker blobs and orange specks): very sticky. Landing on
  it grabs you (you keep only a fifth of your speed), top speed drops to 30%, and jumps launch
  at 55% strength, about 30% of the height (roughly 0.4 instead of 1.3 units), so you can't
  climb a 1-unit step from it. A jump just after stepping off honey is still weak.

- **One way** (diagonal stripes of the platform's own color with empty gaps between them, like
  Minecraft's world border, with a solid frame around each face): you can jump up through it from
  below, and walk through its sides; only its top is solid, and only once your feet are above it.
  Works the same in 3D, in 2D (lined up on screen) and on round walls. Standing on a moving one
  never drops you through it, and one moving down through you never squishes you. Unlike ice and
  honey, its color can still be picked.

## Round walls (2D on a curved surface)

- **F right next to a round wall** (within 1.3 units of its surface) flattens you onto it instead
  of into the usual flat view. Q / E do nothing here: the view turns by itself.
- **Or from the edge of the block leading up to it.** A square block can't hug a curved wall, so
  beside the middle of its front edge there are gaps between it and the wall. Standing anywhere
  along that edge (within 3 units of the wall, and lined up with the block's wrapped copy so
  you land on it) F wraps you too, so you don't have to squeeze into the middle.
- **Nothing behind the wall stops you attaching.** If you're a little too far to wrap (up to 3
  units) and the normal flatten would be blocked (by the round wall's own silhouette, or a wall
  lined up behind it), F attaches you to the round wall instead of refusing. And if something
  lines up with you on the wall itself (a block floating further out at the same angle), you're
  slid along the wall to the nearest free spot (up to 1.5 units either way).
- **You run around the wall** and the camera orbits with you, always on the line from the wall's
  center through you, looking straight at the wall (like Mario Odyssey's 2D tower sections).
  The view stays flat (orthographic), just like normal 2D.
- **The wall unrolls into a flat strip** (Settings > **Flat round walls**, on by default). As you
  attach, the tower's curved surface opens out into a flat rectangle facing the camera and the
  rest of the world stretches with it, so you see everything wrapped around the tower at once:
  a point at angle *a* around the wall is drawn (*a* − the camera's angle) × your circle's radius
  to the side, at its real height, and its distance from the wall becomes its depth. So
  everything lined up with you around the wall lines up with you on screen. Blocks far out from
  the wall look narrower (they cover less angle), the back of the tower is the left and right
  edges of the strip (things fade out as they reach it, rather than being cut in two), and leaving rolls it all back up. With the setting off you get the
  curved view described above. How it works: `scripts/unroll.gd` gives every material in the level a
  copy whose vertex shader bends the world (StandardMaterial3Ds are rebuilt as equivalent shader
  code), driven by two global shader parameters, `unroll_amount` and `unroll_frame`, declared in
  `project.godot`. Signs are moved instead, since they draw their own text.
- **Depth means distance from the wall.** The normal 2D rule carries over: anything that lines up
  with the wall from the camera (same angle around it, same height) is solid, however far out it
  floats. This is done with a wrapped copy of the level's collision (`scripts/wrap_space.gd`).
- **Solid exactly where it's drawn.** In the curved view the camera orbits with you, so a block
  far out from the wall looks wider than its angle suggests (a point d from the axis appears
  d × sin(angle apart) from you). Each block's band is trimmed or widened so you touch it exactly
  when you touch it on screen. In the flat view blocks are drawn exactly at the angles they cover,
  so their bands span exactly those angles. Either way, the part of a block hidden inside the
  tower doesn't count.
- **Leaving** (F again) moves you straight out from the wall onto the real thing you were
  standing on. Jumping above the top of the wall pops you out onto its top; falling below its
  bottom drops you back into 3D.
- **In the normal flat view** a round wall behaves like any other block: its side-on rectangle
  stretches through all of depth. You can stand on its top in 3D and 2D.

## Project layout

```
levels/level_XX.json        The levels (platforms incl. moving ones and surfaces, round walls, coins, spawn, goal, signs), in play order by file name
scenes/main_menu.tscn       Main menu over a random level (main scene)
scenes/level_select.tscn    Level select
scenes/main.tscn            The game: player, camera, HUD, pause menu; builds the chosen level
scenes/level_editor.tscn    The in-game level editor
scenes/player.tscn          Player body and capsule visual
scripts/main.gd             The rules of switching, respawning, winning, next level
scripts/player.gd           Movement, jumping, 2D depth lock, overlap checks
scripts/camera_rig.gd       Follow camera and the 3D/2D transition animations
scripts/level_data.gd       Level format: load/save JSON, list levels, where saves go
scripts/level_builder.gd    Builds a level's nodes from data (game, editor, thumbnails) and back
scripts/main_menu.gd        Main menu: random background level, sweeping camera, buttons
scripts/level_select.gd     Level cards with thumbnails
scripts/level_thumbnail.gd  Miniature render of a level (drawn once)
scripts/level_editor.gd     The editor
scripts/game_state.gd       Remembers the current level and moves between screens (autoload)
scripts/platform.gd         Box platform with 3D + flat collision
shaders/one_way.gdshader    The striped look of one-way platforms
shaders/platform_material.gdshader  Grass, metal, brick, ice and honey looks
shaders/spikes.gdshader     Grey steel spikes with a shine streak
shaders/heat_haze.gdshader  Camera lock fields: red tint and heat-wave ripple of what's behind
shaders/sky.gdshader        Blue sky with clouds and a sun with rays (game, editor, thumbnails, menu)
scripts/round_wall.gd       Round wall (cylinder) with 3D + flat collision and circle math
scripts/wrap_space.gd       Wrapped collision used while flattened onto a round wall
scripts/unroll.gd           The flat round-wall view: bends every material so the wall unrolls into a strip
scripts/settings.gd         Saved settings: fullscreen, volumes + audio buses, compass, flat round walls (autoload)
scripts/sfx.gd              Plays the sounds (autoload): one-shots, the wind and music, loops for ice and platforms
sounds/                     The sounds and music (.ogg), all made by tools/make_sounds.py
tools/make_sounds.py        Synthesises every sound and the music from scratch
scripts/settings_menu.gd    The settings screen (General and Controls pages, key rebinding)
scripts/character_menu.gd   The Character screen (face text, rotate, colour, live preview) and the Locker
icons/hanger.svg            The Locker button's clothes-hanger icon
icons/check.svg             The level select's "cleared" checkmark
scripts/store_menu.gd       The Store screen (storefront; buys hats, masks and outfits with coins)
scripts/outfits.gd          The Store's items: names, slots, prices, colours, 3D models and card pictures
scripts/goal.gd             Level exit
scripts/coin.gd             Collectable coin
scripts/double_jump_pickup.gd  Double jump power-up
scripts/hint.gd             Tutorial sign that appears when you're nearby
scripts/hud.gd, pause_menu.gd, ui_style.gd   On-screen UI
scripts/compass.gd          The compass strip at the top of the screen
scripts/spikes.gd           Spikes (deadly pyramids, 3D + flat hazard collision)
scripts/camera_lock_field.gd, camera_lock_icon.gd   Camera lock fields and their HUD icon
scripts/gravity_field.gd    Gravity fields (see-through box of drifting arrows that turns gravity)
scripts/layers.gd           Physics layer constants
scripts/game_input.gd       All input bindings, rebinding, saved bindings (autoload)
tests/                      Automated tests (see below)
docs/                       Final submission docs: requirements, scenarios (+ screenshots/), testing history, LLM reflection
```

## Testing

```
godot --headless -s res://tests/levels_test.gd   # plays through every level (round walls in the flat view; add "-- --curved" for the curved one)
godot --headless -s res://tests/flow_test.gd     # main menu (random background, sweep, buttons) -> level select -> game -> next level, editor <-> playtest, squish restart, fullscreen
godot --headless -s res://tests/round_wall_test.gd  # round walls: camera, landing, top/bottom, no shortcuts
godot --headless -s res://tests/mechanics_test.gd   # moving platforms (3D, 2D, round walls, saving, squishing), ice, honey, coins, double jump, compass, camera locks, spikes, one-way
godot --headless -s res://tests/gravity_test.gd  # gravity fields: ceilings and walls in 3D, turned 2D side views, top-down 2D, falling the wrong way, saving
godot --headless -s res://tests/character_test.gd  # Character menu: face, rotate, colour, saving, the player wearing it
godot --headless -s res://tests/store_test.gd      # Store and Locker (coins count once, buying, wearing, colours, masks) and level progress (best times, checkmarks)
godot --headless -s res://tests/audio_test.gd     # sounds: every file loads, each event plays its sound, all on the SFX bus
godot --headless -s res://tests/wrap_collision_test.gd  # round walls: blocks are solid exactly where they appear on screen (both views)
godot --headless -s res://tests/unroll_test.gd   # flat round walls: the bend, converting every shader and material, opening and closing
godot --headless -s res://tests/settings_test.gd # settings: volumes, compass toggle, rebinding, saving, reset
godot -s res://tests/editor_test.gd              # editor: click, drag, resize, round walls, save, delete level (needs a window)
godot -s res://tests/fullscreen_test.gd          # fullscreen in a real window, and the embedded-editor notice (needs a window)
godot -s res://tests/screenshots.gd -- <folder>  # renders screenshots (needs a window)
godot -s res://tests/unroll_shots.gd -- <folder> # renders the flat round-wall view opening, around the tower and closing, and the curved view (needs a window)
godot -s res://tests/doc_screenshots.gd -- docs/screenshots  # renders the screenshots in docs/SCENARIOS.md (needs a window)
```

For an exported build, add `*.json` to the export preset's "Filters to export non-resource
files" so the levels are included.

`Prompts.txt` lists every prompt used to build the game, oldest first.

## Sharing the game (Windows installer and Mac app)

`installer/` builds a standalone Windows installer, so people can play without Godot:

```
GODOT=/path/to/godot-4.7 installer/build_installer.sh
```

This exports the "Windows Desktop" preset (one self-contained `DimensionShift.exe`, levels packed inside),
wraps it in an NSIS installer and zips it with an install guide as `export/DimensionShift_Windows.zip`.
On Windows you can instead export from Godot (Project > Export) and run `makensis installer/DimensionShift.nsi`.

The installer is per-user (no admin rights), adds a desktop icon and a Start Menu entry, can launch the game
when it finishes, and registers an uninstaller under Windows "Installed apps".

### Mac

```
GODOT=/path/to/godot-4.7 installer/build_mac.sh
```

This exports the "macOS" preset (a universal app for Apple Silicon and Intel, ad-hoc signed, works from
Linux or Windows too) and zips it with `installer/README_mac.txt` as `export/DimensionShift_Mac.zip`.
It isn't notarized (that needs a paid Apple developer account), so the first launch needs
"Open Anyway" in System Settings > Privacy & Security; the install guide walks through it.
The macOS export needs the ETC2/ASTC texture format, which is turned on in Project Settings
(Rendering > Textures > VRAM Compression).

### Publishing the downloads

Players download the zips from the repository's `INSTALL` branch (the links are in `INSTALL.txt`).
After building both zips, run:

```
installer/publish_install_branch.sh
```

It replaces the `INSTALL` branch with a single commit holding just `DimensionShift_Windows.zip`,
`DimensionShift_Mac.zip` and a copy of `INSTALL.txt`. Rebuilding the branch each time keeps old
installers (about 90 MB per version) out of git history, so cloning `main` stays fast.

