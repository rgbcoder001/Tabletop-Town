# Tabletop Town

An app for board and card games. It opens on a Choose a game screen, and an online room stays together while the host changes games.

## The Scenic Route

The first game: an original life-story board game on a big 3D board, for 2 to 8 players (people or computer), on one screen or online.

- **Classic:** take turns, spin 1 to 10, drive, and a card reveals what the space holds. The road forks after every stop sign and you choose the way. The game saves every turn.
- **Party:** everyone plays at once, with secret goals and mini-games. The game saves every round.
- Both modes let you pick a style, a story, the players and a length, and each keeps its own saved game to continue.
- **Styles** change how it looks: Storybook, 90s Anime, Modern Anime, Pixel Fantasy, 16-Bit and HD-2D.
- **Stories** change the spaces, cards, careers and landscape: A Normal Life, The Hero's Road (fantasy classes and levels) and Star Voyage.
- **Lengths** change the board: about 15, 30, 60 or 120 minutes, with 4, 8, 16 or 32 stretches of road. More people take longer, so the length screen estimates the time for your group.
- **Characters:** 32 men and 32 women. Click a player's face to choose one and change skin color (12), hair color (16) and hairstyle (24).

## Playing online

Everybody needs their own copy of this game, the same version. Several people can share one computer.

1. The host clicks **Play online**, on the first screen or in a game, then **Host a room**, and sends friends the room code.
2. Friends click **Play online**, type the code and click **Join**.
3. From the first screen, the host clicks **Choose a game** and everybody follows. Then the host picks the mode, style, story and length with **Change**, adds computer players if wanted, and clicks **Start**.

Only the host's computer has to let people in:

- Firewall: allow TCP port 24565. With ufw: `sudo ufw allow 24565/tcp`
- Router: the game asks it to open the port. If it won't, **Friends can't join?** in the room shows what to do, including Tailscale and using a server.

If somebody's line drops they get back in by themselves, or they can restart and join with the same code. After 45 seconds the computer plays for them until they return. The host can stop and pick **Continue our game** another day.

To try it alone, start a second copy with `./play.sh -- second` and join with the same code.

`./server.sh [port]` runs a room server without a game, for a computer that everybody can reach. Hosts then enter its address under **Friends can't join?**.

Everybody can **Say** a quick phrase (T on a keyboard, pressing the right stick on a controller), and each player reads it, and the whole game, in their own language.

## Controls and accessibility

- Controller: D-pad or left stick moves, A chooses, B goes back, LB/RB turn pages, Menu pauses, View reads the screen aloud. One shared controller or one each both work.
- Keyboard: arrows, Enter, Esc, F11. Mouse and touch: press things directly.
- **Languages:** English, Spanish and Filipino. The app follows the device, or choose one under Options.
- **Screens:** it fits every shape, from 5:4 and 4:3 to 32:9, and the cutouts of phones. F11 or Options fills the screen.
- **Two screens:** on Android devices with two, the board gets one to itself and the scores, cards, menus and mini-games go on the other, squarer one. **Two screens** under Options swaps them or turns it off. It starts and stops by itself when a screen comes or goes. Needs Android 8.
- **Extra smooth**, under Options on phones whose screen shows more than 60 pictures a second, lifts the limit of 60.
- Options (main menu or pause): language, text size, high contrast, less motion, names over cars, sound and music volume, reading aloud, vibration, swapped A/B, hold instead of tapping, mini-game keys and speed, tips for new players.
- **Graphics** has Full, High, Light and Lightest. Automatic starts with Full (Light on phones and on graphics built into the processor) and steps down until drawing keeps up with the screen. High leaves out lens blur and corner shading. When nothing moves, the app draws fewer pictures a second to save power.
- **Scrapbook**, on the first screen, keeps who won and the life stories of the last 300 games. It stays on this device.
- The code is in `game/scripts/`: `pad.gd` (controllers), `access.gd` (settings), `options.gd`, `typing.gd` (on-screen keyboard), `marks.gd` (player shapes), `duo.gd` (two screens, with the Android part in `game/android/`). `game/tests/pad.gd` checks them.

## Copies for other computers

`builds/` has Windows, Linux, Mac and Android copies that can share online rooms. Everybody needs a copy from the same build.
To make them again, run this in `game/` (also with `Linux` and `Mac`):

    ../godot/godot --headless --path . --export-release Windows ../builds/windows/Tabletop-Town.exe

They aren't signed: Windows may say "unknown publisher" (More info, Run anyway), and a Mac needs System Settings, Privacy & Security, Open Anyway.
`builds/android/Tabletop-Town.apk` is for phones and tablets: send it over, open it, and allow installing from that app when Android asks.
`./android.sh` builds it again. Keep the `keystores` folder in Godot's data folder (`~/.local/share/godot`): phones only accept updates signed with the same key. For a new version, also raise `version/code` in `game/export_presets.cfg`.

## Running it

- Play: `./play.sh`
- Edit: `./godot/godot --path game --editor`
- Mini-game keys: A, F, J and L for players one to four, and 1, 4, 7 and 0 for players five to eight. Clicking your own card works too. You can turn mini-games off in the menu.
- Keys: Enter or Space presses the highlighted button, Esc opens the menu (sound, speed), F11 is fullscreen.

## Where things are

The app is split in two. `game/scripts/` is shared by every game: windows, players, characters, styles, controllers, options, saving and online rooms. Each game has a folder of its own in `game/games/`.
To add a game, read [ADDING_GAMES.md](ADDING_GAMES.md).

- `game/scripts/games.gd`: the list of games. `hub.gd` is the Choose a game screen.
- `game/scripts/table.gd`: what every game's screen is built on.
- `game/games/scenic/content.gd`: all careers, homes, goals, events, ventures and votes. Start here to add your own.
- `game/games/scenic/game.gd`: the rules. The numbers that set the pace are at the top.
- `game/games/scenic/classic.gd`: what only Classic does: roads, paydays and the wheel.
- `game/games/scenic/stories.gd`: the stories and lengths: chapters, stop signs and what each road holds.
- `game/games/scenic/cards_life.gd`, `cards_fantasy.gd`, `cards_space.gd`: each story's cards, classes, monsters and names. Copy one to start a new story.
- `game/games/scenic/party_cards.gd`: what Party adds to each story: goals, homes, quests, ventures, votes and wording.
- `game/games/scenic/targets.gd`: how high each secret goal is, for every story and length. Made by `sh game/tests/balance.sh targets`.
- `game/scripts/worlds.gd`: the fantasy and space models: castles, rockets, wagons, monsters and headgear.
- `game/scripts/pixels.gd`: turns 3D models into pixel sprites for the 16-Bit and HD-2D styles, plus their trees and lettering.
- `game/scripts/themes.gd`: colors and style of every style. Copy an entry to start a new one.
- `game/games/scenic/land.gd`: the 3D board: hills, river, roads, spaces, spinner and light. Road bends are listed at the top.
- `game/scripts/kit.gd`: every 3D model (cars, people, buildings, trees) and how each theme shades them.
- `game/scripts/scene_art.gd`: the live 3D scene on each card, and the portraits.
- `game/games/scenic/minigame.gd`, `dial.gd`: party mode's 3D mini-games and compass. `game/scripts/stage.gd` holds the light and backdrop shared by all small scenes.
- `game/scripts/figure.gd`: the 3D characters. `people.gd` holds their looks and painted faces. `game/games/scenic/vehicles.gd` is the pixel cart.
- `game/scripts/cast.gd`: the 64 characters, skin colors, hair colors and hairstyle names. `wardrobe.gd` is the screen to choose them.
- `game/scripts/net.gd`: the line to an online room, room codes and the order of choices. Raise `VERSION` when you change rules or cards. `room_server.gd` passes the messages on.
- `game/games/scenic/bot.gd`: computer players.
- `game/games/scenic/scenic.gd`, `board_view.gd`: this game's screens; camera, cars and floating labels.
- `game/tests/balance.sh`: simulates thousands of games and prints how fair the goals are. Add `classic`, `goals`, `track` or `targets` to run one part.
- `game/tests/play_all.sh`: plays 43 whole games with real clicks and key presses.
- `game/tests/play_online.sh`: plays online games between copies of the game with delay, lost connections and restarts, and checks that every copy agrees.
- `game/tests/play_hub.sh`: checks the Choose a game screen and a room that moves between two games, using the tiny sample in `game/tests/dice/`.
- `game/tests/net.gd`: checks rooms and codes without the game.
- `game/tests/screens.gd`: opens every menu in a window of any size and checks that everything is on the screen. Set `TONGUE=es` or `fil` for another language.
- `game/tests/shapes.gd`, `boards.gd`: cards at many screen shapes, and boards built in the background.
- `game/tests/extras.gd`: the scrapbook, quick phrases and tips.
- `game/tests/bench.gd`, `perf.gd`: how fast a board is drawn, and where the time goes.
- `game/tests/cost.gd`: what each graphics effect costs. `look.gd` also prints the cost of every camera.
- `game/tests/words.gd`: lists texts that a language lacks.
- `game/lang/`: the translations. `game/scripts/lang.gd` explains the format.
- `game/scripts/talk.gd`, `tips.gd`, `history.gd`, `scrapbook.gd`, `music.gd`: quick phrases, tips, the kept games and the music.
- `tools/music.py`: writes the six pieces of music (needs Python with numpy, and ffmpeg).
- `game/tests/cast.gd`: saves pictures of every character and hairstyle.
- `game/tests/look.gd`: saves pictures of the board from every camera.
- `game/tests/spacing.gd`: checks that spaces never crowd each other.
- `game/tests/cards.gd`: saves pictures of every card scene.
- `game/tests/party.gd`: saves pictures of the mini-games and the compass.
- `game/tests/gear.gd`: saves a picture of every class headgear.
