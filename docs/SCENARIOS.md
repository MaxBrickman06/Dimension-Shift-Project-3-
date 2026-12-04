# Dimension Shift: End-to-end scenarios

Six scenarios that each run from start to finish in the released game. Every screenshot is from
the current build, rendered by [`tests/doc_screenshots.gd`](../tests/doc_screenshots.gd)
(`godot -s res://tests/doc_screenshots.gd -- docs/screenshots`). The demo video shows
scenarios 1-4 played live in one take: https://youtu.be/KU9zh3JzCi0

Requirement IDs refer to [`REQUIREMENTS.md`](REQUIREMENTS.md).

---

## Scenario 1: A classmate installs the game and learns to flatten

**User:** a classmate on a Windows PC who has never played the game and doesn't have Godot.
**Goal:** install the game and get through the first levels. (D-1, D-3, G-1 to G-7, U-1, U-2)

**Steps**

1. Open `INSTALL.txt` (or the repo's `INSTALL` branch) and click the Windows download link.
2. Extract `DimensionShift_Windows.zip` and run `DimensionShift_Setup.exe`. On "Windows protected your PC", click More info > Run anyway. Click Install, then Finish with "Play Dimension Shift now" ticked.
3. The main menu opens over a random level with a sweeping camera. Click **Play**.
4. Pick **Level 1 · Starting Line**, walk and jump to the golden goal.
5. In **Level 2 · Paper Thin**, the next platform is far too far to jump to. Press **F**: the world flattens into 2D, the gap closes on screen, and the player walks across.
6. Touch the goal. The banner shows coins, time and "New best!". Press Enter for the next level.

**Result:** the game is installed with a desktop icon and Start menu entry, without admin rights, and
the player has learned the core idea: in 2D, anything that lines up on screen can be reached.

| Main menu | Level 2 in 3D | Level 2 flattened | Level complete |
|---|---|---|---|
| ![Main menu](screenshots/01_main_menu.png) | ![Level 2, 3D](screenshots/04_level02_3d.png) | ![Level 2, 2D](screenshots/05_level02_2d.png) | ![Level complete](screenshots/06_level_complete.png) |

---

## Scenario 2: A player makes their own character

**User:** a player who wants their character to look like their own.
**Goal:** change the face and colour. (U-7)

**Steps**

1. On the main menu click **Character**.
2. In **Face**, replace `XD` with up to 3 characters, e.g. `:D`. Press **↻** to turn it a quarter turn.
3. Pick a colour from the swatches, or any colour with **Any colour**.
4. Click **Back**. Start any level.

**Result:** the preview turns to show the new look straight away. It is saved and the player wears it
in every level and on the next launch.

![Character screen](screenshots/02_character.png)

---

## Scenario 3: A player earns coins and spends them in the Store

**User:** a player who has finished a few levels.
**Goal:** buy items with the coins they found and wear them. (M-4, U-3, U-8, U-9)

**Steps**

1. Open **Store** from the main menu with no coins: `Coins: 0`, every card greyed out.
2. Play levels 1-3, grabbing the 3 coins in each (the HUD shows `Coins 2 / 3` while playing).
3. Back on the level select, each cleared level has a green checkmark, `Coins 3 / 3` and a best time.
4. Open **Store** again: `Coins: 9`. Click **Ball cap** (3) and **Bow tie** (3). They change to **Owned** and the balance drops to 3.
5. Open **Character**, click the **hanger** (Locker). Pick the **Hat** slot > Ball cap and the **Outfit** slot > Bow tie, and change the cap's colour.

**Result:** the player wears the cap and bow tie in every level. Replaying a level doesn't earn more
coins, because each coin counts once.

| Store with no coins | Progress on the level select |
|---|---|
| ![Store, 0 coins](screenshots/03_store_empty.png) | ![Level select progress](screenshots/07_level_select_progress.png) |

| After buying two items | Wearing them in the Locker |
|---|---|
| ![Store, items bought](screenshots/08_store_bought.png) | ![Locker](screenshots/09_locker.png) |

---

## Scenario 4: A level designer builds and playtests a level

**User:** a player (or me) designing a new puzzle.
**Goal:** build a level, check it lines up in 2D, test it and save it. (E-1 to E-7)

**Steps**

1. On the level select click **+ New level** (or **Edit** on an existing level). Type a name in **Level name**.
2. **+ Add ▾ > Platform**, then drag it. The inspector on the right sets exact position, size, surface (normal, ice, honey, one-way), material and colours, and "Moves by" for a moving platform.
3. Add a **Coin**, **Spikes** or any other object from the same menu. Ctrl+Z undoes any mistake.
4. Click **2D N/S** and **2D E/W** to see the level flattened exactly as the player will, and line up the jumps.
5. Click **▶ Play** to playtest, unsaved changes included; leave the playtest to come back.
6. Click **Save**. The level appears in the level select (as Level 31 for a new one).

**Result:** a saved, playable level made without touching Godot or any files. Coins picked up while
playtesting don't count toward the Store.

| Editor (3D) | The same level in the 2D N/S preview |
|---|---|
| ![Editor](screenshots/10_editor.png) | ![Editor 2D preview](screenshots/11_editor_2d.png) |

---

## Scenario 5: An experienced player takes on the later mechanics

**User:** a player who has finished the tutorial levels.
**Goal:** solve levels built on round walls and gravity fields. (M-1, M-1d, M-9, L-4)

**Steps**

1. Play **Level 11 · Lighthouse**. Walk up to the tower and press **F**: the curved wall unrolls into a flat 2D strip, and blocks far out from the tower line up as stairs.
2. Climb round the tower to the goal; ledges on the far side appear at the strip's left and right edges.
3. Play **Level 25 · Ceiling Walk**: jump up into the purple gravity field and walk along the ceiling.
4. Play **Level 27 · Overhead**: flatten, then step into a field that pulls into the screen; the 2D view becomes a top-down maze.

**Result:** the player has used each mechanic the way its tutorial level teaches it; levels 28-30
then combine every mechanic.

| Round wall unrolled (level 11) | Gravity field (level 25) | Top-down field (level 27) |
|---|---|---|
| ![Round wall](screenshots/12_round_wall_unrolled.png) | ![Level 25](screenshots/13_level_25_gravity.png) | ![Level 27](screenshots/13_level_27_gravity.png) |

---

## Scenario 6: A player changes the controls

**User:** a player who prefers different keys (e.g. a left-handed mouse user).
**Goal:** rebind a control. (U-5, U-6)

**Steps**

1. Main menu (or Esc in a level) > **Settings** > **Controls**.
2. Click a key slot next to an action, e.g. Switch 2D / 3D, then press the new key. Esc cancels; Delete clears the slot.
3. If the key was used by another action, the message under the list says which action lost it.
4. Click **Back**.

**Result:** the new key works straight away, is saved, and the controls reminder at the bottom of the
game screen shows it. **Reset controls to default** puts everything back.

![Settings, Controls page](screenshots/14_settings_controls.png)
