# Adding a game to Tabletop Town

A new game brings its rules, its board or cards, and its art. The app already does the rest: the Choose a game screen, player setup and the 64 characters, the six styles, controllers, touch, accessibility options, saved games and online rooms.

`game/tests/dice/` is a complete example in two short files. Copy it to start.

## 1. Make a folder

`game/games/<id>/` with:

- **Rules** (`rules.gd`), without any screen code. It needs `players`, `rng`, `setup(players, seed)`, `save()`, `restore(data)` and `is_over()`. `setup` gets a name, a character, a color and whether it is a computer for each player; give each an `id`, counting from 0.
- **Screen** (`<id>.gd`), starting with `extends "res://scripts/table.gd"`. At least `_id()`, `_new_game()`, `_progress()`, `_help()` and `_play()`.
- **Scene** (`<id>.tscn`), a copy of the example's with the path to your screen script.
- **Cover** (optional): a Control with `open()` and `fit(panel_height)`, shown behind the Choose a game screen. See `games/scenic/cover.gd`.

## 2. List it

Add an entry to `list` in `game/scripts/games.gd`: id, name, a line about it, time, fewest and most players (8 at most), scene and the name for its saved games. Never change `id` or `file` once people have the game.

Raise `VERSION` in `game/scripts/net.gd`, so that everybody in a room has the same games.

## 3. Write `_play()`

- Call `_keep()` at the start of every turn. It saves the game, and online it lets people come back in at that point.
- Call `_forget()` when the game is over, then `_fresh_page()` and show the results.
- Use `_label`, `_button`, `_card`, `_tile` and `_place` for everything on screen. Text size, high contrast, controller highlight and reading aloud then work by themselves.
- Use `_wait(seconds)` for pauses, so the game speed option works.

## 4. Online

Every computer runs the same game from the same seed, and only choices travel. So:

- All luck comes from the rules' `rng`. Never use `randi()` or the clock for anything that matters.
- One player decides: `_ours(player, button, value, computer, use)`.
- Everybody decides at once: `_together(ask, computer, use)`.
- `computer` must return a sensible choice, for people whose connection is gone.
- Call `_curtain(player, what)` before showing something secret, such as a hand of cards. Online and with one person per screen it does nothing.

## 5. More hooks

All of them are at the end of `game/scripts/table.gd` with a line each: extra setup screens (`_steps`, `_fill_step`), choices that go along to an online room (`_terms`, `_use_terms`, `_about`), settings of your own (`_load_own`, `_store_own`, `_own_options`), several saved games (`_save_key`), and a menu of your own (`_menu`).

Put your board in `holder` and make it `view.size` large: that is the whole window, or the whole far screen of a device with two. `_open_sky()` says how far down the panels leave it visible. Nothing else is needed for two screens.

`_moving()` says whether your board is in motion, so that the app can rest when it isn't. `_record()` adds a finished game to the scrapbook. `tips.show_once()` explains a step the first time somebody meets it.

## 6. Translate it

Write everything in English, then add the texts to `game/lang/es.txt` and `fil.txt`. [AGENTS.md](AGENTS.md) has the details.

## 7. Check it

`sh game/tests/play_hub.sh` checks the shared parts with the example game. `tests/hub.gd` shows how to press buttons and compare two copies online; do the same for the new game.
