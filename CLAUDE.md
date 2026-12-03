# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this is

An Othello GUI game written in [Red](https://www.red-lang.org/) (targets Red 0.6.6, `Needs: View`; on Linux it runs on the GTK backend). Each side can be a human or the computer. The whole game is `othello.red`, which has no external dependencies. Stones are drawn with Draw, so there are no image assets.

## Commands

```sh
red othello.red        # run in the GUI console
red-cli othello.red    # run from the terminal, errors print to stdout
```

There are no tests, linter, or build scripts in the repo.

### Testing without a test suite

Everything above the `; ---- main ----` marker only defines things; the three lines below it start the game. A throwaway script can load the definitions and exercise them headlessly:

```red
Red [Needs: View]
src: read %othello.red
do copy/part src find src "; ---- main ----"
; now call valid-moves, flips-for, choose-move, new-game, click-square, tick ...
```

`click-square` and `tick` drive a whole game without a window (`tick` is what the timer calls). Shorten `THINK-TIME`, `MOVE-DELAY` and `PASS-DELAY` in such scripts.

Limits found on this GTK build: `to-image` on a face crashes, `draw` onto an `image!` renders nothing, and face timers only fire under a blocking `view`, not under a `do-events/no-wait` loop. Visual changes cannot be checked from a script; ask the user to look.

## Red 0.6.6 gotchas that already bit this code

- Words are case-insensitive: a local named `rays` is the same word as the global `RAYS`.
- Integer division returns a float (`7 / 8` is `0.875`). Wrap in `to integer!` where an integer is needed.
- In a `react` block, a source path deeper than `object/field` (such as `counter/count/1`) still updates on change but is not evaluated when the layout is built, so the face starts blank. Use `pick obj/field n`.

## Architecture

### Board and rules

A board is a flat block of 64 cells, row by row: `1` White, `2` Red, `3` empty (`EMPTY`). White moves first. The player numbers double as indexes into `PLAYER-NAME`, `PLAYER-COLOR` and `STONE-DRAW`, and `opponent` is `3 - player`.

`RAYS` is precomputed at load: for each square, the list of squares walked outward in each direction. `flips-for board player pos` walks those rays and returns the stones a move would flip; an empty result means the move is invalid. It assumes `pos` is empty, so callers check that first. `valid-moves` and the search are built on it. These functions are pure and take any board block, which is what lets the search and the tests reuse them.

### Computer player

`choose-move` runs iterative-deepening negamax with alpha-beta (`negamax`) until `THINK-TIME` is up, then returns the best move of the last completed depth. The time check throws `'timeout` under the name `'search` from inside the recursion, so each iteration works on its own copy of the board and `negamax` makes and unmakes moves in place.

Evaluation is the positional table `WEIGHTS`; once `ENDGAME-EMPTIES` or fewer squares are empty it switches to plain stone count (`ONES`). Finished games score `WIN-SCALE` times the stone difference so they outrank any positional score. `ORDER` is the square order the search tries (highest weight first). Root moves are shuffled so equal moves vary between games.

### State and the reactive UI

Three reactors hold what the window shows: `board` (`square`), `status` (`text`, `color`, `count-1`, `count-2`, `over?`) and `kinds` (`kind-1`, `kind-2`, each `"Human"` or `"Computer"`). Faces follow them through `react` blocks; game code changes state and never touches faces. `play-move` builds the new board on a copy and assigns `board/square` once, so each move causes one round of reactions. `player`, `notice?` and `resume-at` are plain globals.

`init-window` builds the VID block. The 64 squares are `base` faces generated with `compose/deep`, each with its position spliced into its own `react` and `on-down` blocks. Buttons are also `base` faces (style `btn`) rather than native buttons, so the dark colour scheme does not depend on the GTK theme.

### Turn flow

- `click-square` is the human entry point; it ignores clicks when the game is over, a pass notice is up, it is the computer's turn, or the move is invalid.
- `play-move` applies a move and calls `advance`, which hands the turn over, or announces a forced pass (`notice?` on, shown for `PASS-DELAY`, same player moves again), or calls `end-game` when neither side can move.
- `tick` runs from a timer attached to the "New Game" button. It clears an expired pass notice and, when the current player is the computer and `resume-at` has passed, calls `choose-move` and plays it. The search blocks the UI for up to `THINK-TIME`. `announce` sets `resume-at` to now plus `MOVE-DELAY`, which is what paces computer-vs-computer games.
- `new-game` resets state in place; the window is never rebuilt. Closing the window or clicking "Quit" ends `view` and the program.
