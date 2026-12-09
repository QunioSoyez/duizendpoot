<p align="center"><img src="docs/logo.png" alt="Duizendpoot logo" width="400"></p>

# Duizendpoot

A Tamagotchi-style **desktop pet for Windows**: a little pixel-art centipede ("duizendpoot" is Dutch for centipede) that lives on top of your desktop, wanders over your windows, and needs looking after.

Feed it, pet it, clean it, play with it and put it to sleep. With good care it earns XP, grows new body segments and evolves through 3 forms. If you neglect it, it sulks in its log, loses segments and can de-evolve.

> **Status:** early development. Nothing to install yet.

## Looking after it
The same guide is in the app: right-click the tray icon (by the clock) and choose **Help**. On first start your pet says hi and points you there.

**Meters.** Your pet has five meters, and 100 is good. Click the pet (or tray **Meters**) to see them.
- **Fullness:** feed it.
- **Energy:** let it sleep. Food helps a little too.
- **Clean:** give it a bath with the sponge.
- **Fun:** throw the ball, or pet it.
- **Affection:** pet it, feed it and play with it.
- **Happiness** is the average of the other five.

When a meter drops to 25 or below, its bubble pops up over the pet's head. Meters keep dropping slowly while the app is closed, but never below 10.

**Care.** The care toolbar sits right of the log, in the bottom-right corner (the little arrow tab on its left folds it away).
- **Food:** drag it onto the desktop and let go. The pet walks over and eats it.
- **Pet:** rub the mouse back and forth over the pet (no button).
- **Sponge:** drag it over the pet and scrub until it sparkles.
- **Ball:** drag it out and let go while moving to throw it. The pet fetches it.
- **Sleep:** press it or click the log. The pet sleeps in the log until it's full of energy. Click to wake it early.

A greyed-out item is resting; the number is the seconds left. Drop an item on the toolbar or log to put it back.

**Home & moods.** The log is the pet's home. It sleeps, sulks and hides in there.
- **Playful** (lots of Fun): it chases your mouse. Right-click the pet or use tray **Chase mouse** to turn chasing off.
- **Tired:** it slows down, then goes to bed by itself.
- **Sulking** (very unhappy): it pouts in the log for a couple of minutes, then comes out. Food or Ball cheers it up at once. No XP while it sulks.
- Now and then it **hides** in the log for a bit. Click the log, or press Food, Sponge or Ball, to bring it out.

**Growing.** Care earns XP (up to a daily limit), and a happy pet earns a little on its own. Enough XP grows a new body segment. After 10 new segments it's ready to evolve: an arrow bobs over its head, and you click the pet when you want to watch. It goes from form 0 to 1 to 2; form 2 is the last one, fully grown at 15 segments. Away more than 3 days? It loses a segment for each extra day and can go back a form. A weekend away is always safe.

**Tray & tips.**
- Left-click the tray icon to hide or show the pet; right-click it for the menu.
- **Ctrl+Alt+D** hides or shows the pet, the log and the toolbar from anywhere, e.g. before you share your screen.
- The pet hides by itself while a game or video is full-screen, and comes back after.
- Drag the pet to move it. Tray **Pet size** makes it 2× or 3×; **Rename** gives it a new name.
- **Sound** starts off; turn it on in the tray. **Start with Windows** starts the pet when you log in.
- The pet keeps living while hidden. It's saved every minute and when you quit.

## Built with
- [Godot 4](https://godotengine.org/) (GDScript)

## Install (once released)
Download `Duizendpoot-<version>-setup.exe` from [Releases](https://github.com/QunioSoyez/duizendpoot/releases) and run it (Windows 10 or 11, 64-bit). It installs just for you (no admin rights) with a Start menu shortcut, and can start the pet with Windows.
The installer isn't code-signed yet, so Windows SmartScreen may warn about an "unknown publisher". Click **More info → Run anyway** to continue.
Uninstalling (Settings → Apps → Installed apps) keeps your pet: the save stays in `%APPDATA%\Duizendpoot`.

## Building a release
Needs the Godot 4.6.2 export templates (editor: Editor → Manage Export Templates) and [Inno Setup 6](https://jrsoftware.org/isinfo.php). From the repo root:
1. Release DLL (only after C++ changes): `cd native`, then `scons target=template_release`.
2. Export: `Godot_v4.6.2-stable_win64_console.exe --headless --path . --export-release "Windows Desktop" build\Duizendpoot.exe` (writes the exe and the DuizWin DLL to `build\`).
3. Installer: `ISCC.exe installer\duizendpoot.iss` (writes `dist\Duizendpoot-<version>-setup.exe`).
Bump the version in `project.godot`, `export_presets.cfg` (file and product version) and `installer\duizendpoot.iss` together. Icons come from `tools\art\make_icons.py`.

## License
- **Code:** MIT. See [LICENSE](LICENSE).
- **Art** (sprites, images, logo, sounds): © Michael Barnes, all rights reserved. Not covered by the MIT license.
