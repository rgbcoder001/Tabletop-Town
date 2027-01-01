# How we work on Tabletop Town

For people and coding agents. Tabletop Town is a Godot 4.8 app, in GDScript, that holds many board and card games. [README.md](README.md) lists what each file does, [ADDING_GAMES.md](ADDING_GAMES.md) explains how to add a game.

## The repository is public

- Commits and tags use a GitHub noreply address. Once per clone:

  ```sh
  git config user.name "<your GitHub username>"
  git config user.email "<id>+<username>@users.noreply.github.com"
  git config core.hooksPath .githooks
  ```

  The `pre-push` hook and the `identity` CI job check this. Don't bypass them; fix the identity.
- Keep personal details out of files: names, hardware, home network, folder paths.
- Never commit signing keys or passwords. Losing the Android key means phones can't update, so keep a backup of it somewhere else.

## Our own work only

Rules ideas are free to use; names, art, text, sounds and board layouts of other games are not. Everything here is original. Don't use other companies' product names in titles, descriptions, release notes or tags.

## Where code goes

- `game/scripts/` is shared by every game and never mentions one. What a game needs from it becomes a hook in `table.gd` with a sensible default.
- `game/android/` is the only Java: it shows a picture on a second display. After changing it run `sh game/android/build.sh` and commit the new `second_screen.dex`; builds use that file, so nobody else needs Java. Methods take and return words or Android objects, since numbers get lost between Godot and a class it loaded itself.
- `game/games/<id>/` is one game. Games don't load each other's files.
- Rules files contain no screen code, so they can be tested and simulated without a window.

## Rules that keep online play working

Every computer in a room plays the same game from the same seed, and only choices travel.

- Luck that matters comes from the rules' `rng`. Never `randi()`, `randf()`, `shuffle()`, the clock or the frame rate.
- Anything that changes the game happens in the same order everywhere. Don't change it from animations or timers.
- Raise `VERSION` in `net.gd` when rules, cards, messages or the list of games change.
- Saved games must keep loading. If their contents change, read the old form too, and never rename a game's `id` or `file`.

## Everyone can play

- Every screen works with a controller, keyboard, mouse and touch. Something must be highlighted whenever a choice is open, and Back must lead somewhere.
- Build screens from the helpers in `table.gd`; text size, high contrast and reading aloud then come along.
- Screens are 1600 wide and `H` high, which is 900 or more: 4:3 screens are taller. Use `H`, `_stretch()` and `_center()`, and keep things out of the `cutout`. Wider screens show more of the board at the sides.
- `_place()` makes letters smaller when words don't fit their box. Leave room anyway: Spanish and Filipino are often a third longer.
- Some devices have two screens: `tests/ui_play.gd` and `tests/screens.gd` pretend to with `DUO=1920x1080` in front and a 1280x960 window, or the other way round with `NEAR=1280x960` too.
- Check new screens at the largest text and in high contrast. Color is never the only sign: use `marks.gd` shapes too.
- Respect `Access.calm` for movement and `Access.timing` for anything against the clock.

## Languages

- Write English in the code. Godot translates labels and buttons when they are drawn; text painted by hand or read aloud goes through `Lang.t()`.
- Everything in rules, saved games and online messages stays English, so each player can read their own language.
- Add each new text to `game/lang/es.txt` and `fil.txt`: the English line, the translation, an empty line. Keep `%s`, `%d` and `{n}`; write `{1}`, `{2}` if they change places.
- To find what is missing, play a game with `TONGUE=es` in front of `tests/ui_play.gd`. It prints `UNTRANSLATED` lines. Translations by people who speak the language are very welcome.

## Speed

- Measure before changing anything: `tests/perf.gd` prints how long boards take to build and frames take to draw. Look at weak graphics hardware, not only at a fast computer (`--gpu-index` picks another graphics chip).
- So far the time goes to the graphics card, not to scripts. Use fewer and cheaper things on screen before thinking of C++.
- The goal for Full: 200 frames a second at 5120x2160 on a high-end graphics card, from every camera and on the longest board. Check with `tests/bench.gd`, `tests/look.gd` and `tests/cost.gd`, one at a time, with nothing else running.
- A sun with a size, large shadow maps and high blur quality cost milliseconds and look the same. Compare pictures before paying for an effect.
- Costly effects go behind `Access.full()`.
- Phones draw with the simpler Compatibility renderer. Light a scene whose sun casts shadows with `Access.shine()`, or phones wash it out, and compare pictures from both: `tests/look.gd` with `--rendering-method gl_compatibility`.
- Consider C++ (GDExtension) only for a measured bottleneck that better GDScript can't fix. It has to be built for Windows, Linux, Mac and Android each time.

## Style

- Tabs, static types where Godot can tell them, short names, and a `##` line on what a script is for.
- Comments say why, not what. Text on screen is plain and short.
- GDScript traps: lambdas copy local variables; `var x :=` needs a typed right side; a script can't redeclare a constant or variable of the one it extends.

## Before a pull request

One branch per change, `feat/...` or `fix/...`, and a pull request into `main`. Run, from the project folder:

| What | Command | Takes |
|---|---|---|
| Every script parses | `sh game/tests/check.sh` | seconds |
| Menus, rooms, switching games | `sh game/tests/play_hub.sh` | under a minute |
| Controller, rooms and codes | `tests/pad.gd`, `tests/net.gd` | under a minute |
| Scrapbook, phrases, tips, boards, shapes | `tests/extras.gd`, `tests/boards.gd`, `tests/shapes.gd` | under a minute |
| One whole game in a real window | `tests/ui_play.gd` without `--headless` | a minute |
| 43 whole games | `sh game/tests/play_all.sh` | minutes |
| 12 online games with bad connections | `sh game/tests/play_online.sh` | minutes |

Look at pictures of any screen you changed, in a 3D style and a pixel style. Say in the pull request what you tested and what you couldn't.

## Releases

1. Raise the version in `game/export_presets.cfg` (Mac twice, Android `version/name`) and Android's `version/code`.
2. Write `.github/release-notes/v<version>.md`, and say whether everybody in a room needs the new version.
3. Tag `v<version>`. CI builds the copies and makes the release.
