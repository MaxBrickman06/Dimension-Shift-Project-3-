DIMENSION SHIFT - how to install on a Mac
=========================================

1. Double-click DimensionShift_Mac.zip to unzip it (Safari may already have
   unzipped it for you). You'll get "Dimension Shift.app".
2. Drag "Dimension Shift.app" into your Applications folder.
3. Double-click it to open. The first time, macOS will stop it, because the game
   isn't from an Apple-registered developer. To let it run:

   macOS 15 (Sequoia) or newer:
     a. Click "Done" on the warning.
     b. Open System Settings > Privacy & Security.
     c. Scroll down to the message about "Dimension Shift" and click
        "Open Anyway", then enter your password and click "Open".

   macOS 14 (Sonoma) or older:
     a. Right-click (or Control-click) the app and choose "Open".
     b. Click "Open" in the box that appears.

   You only have to do this once. After that it opens normally.

4. If macOS says the app "is damaged and can't be opened", it isn't damaged. Open
   Terminal (Applications > Utilities > Terminal), paste this line and press Return:

     xattr -cr "/Applications/Dimension Shift.app"

   Then open the game again.

No Godot install is needed. Works on Apple Silicon (M1 and newer) and Intel Macs.
Requires macOS 11 (Big Sur) or newer on Apple Silicon, macOS 10.13 or newer on Intel.

To uninstall: drag "Dimension Shift.app" from Applications to the Trash.

CONTROLS (can be rebound in Settings)
  Move: WASD or arrow keys    Jump: Space
  Flatten 2D/3D: F (or right-click / Tab)    Rotate view: Q / E
  Restart level: R    Fullscreen: F11 (fn+F11 on most Mac keyboards)    Pause: Esc
