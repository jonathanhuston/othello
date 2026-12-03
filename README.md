# othello.red

Othello in [Red](https://www.red-lang.org/), with a dark interface and a computer opponent.

## Running

You need Red 0.6.6 with View support (get it from the [Red download page](https://www.red-lang.org/p/download.html)). Then:

```sh
red othello.red
```

The game is a single file with no other dependencies.

## Playing

White moves first. Click an empty square to place a stone; clicks on squares that would not flip anything are ignored. If a player has no legal move, the game says so and the turn passes back. The game ends when neither side can move.

The buttons along the bottom:

- **White: Human / Computer** and **Red: Human / Computer** switch who controls each side. Any combination works, including computer against computer, and you can switch in the middle of a game.
- **New Game** resets the board at any time.
- **Quit** exits, as does closing the window.

## The computer player

The computer searches with negamax and alpha-beta pruning, deepening one ply at a time until its time budget runs out, then plays the best move from the last depth it finished. It judges positions with a table of square weights that favours corners and edges and avoids the squares next to corners. For the last twelve empty squares it counts stones instead.

The timings are constants at the top of `othello.red`:

| Constant | Default | Meaning |
| --- | --- | --- |
| `THINK-TIME` | 1.0 s | Search time per computer move. Raise it for a stronger, slower opponent. |
| `MOVE-DELAY` | 0.8 s | Pause before each computer move, so you can follow the game. |
| `PASS-DELAY` | 2.0 s | How long a forced-pass notice stays on screen. |

## How it is built

- **Reactive interface.** Game state lives in a few reactors, and every face in the window follows them through its own `react` block. Game code only changes state.
- **Squares as actors.** Each of the 64 squares is generated with its own position built in. It paints itself from the board and reports its own clicks.
- **Drawn graphics.** Stones are circles drawn with Red's Draw dialect, and the buttons are plain faces rather than native widgets, so the colours do not depend on the system theme.

## History

This started as a first stab at Othello in Red 0.6.3, grown out of a tic-tac-toe prototype. It was rewritten for 0.6.4 around the reactive interface, and again for 0.6.6, which added the dark theme, the drawn stones, the player modes and the search-based computer player.
