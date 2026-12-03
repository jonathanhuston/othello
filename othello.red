Red [
    Title:  "Othello"
    Author: "Jonathan Huston"
    Needs:  View
    Deps:   Red 0.6.6
]

; ---- settings ----

THINK-TIME: 0:0:1.0         ; search budget per computer move
MOVE-DELAY: 0:0:0.8         ; pause before a computer move, so moves can be followed
PASS-DELAY: 0:0:2.0         ; how long a forced-pass notice stays up

BG-COLOR:     0.0.0
SQUARE-COLOR: 38.38.38
BUTTON-COLOR: 60.60.60
TEXT-COLOR:   230.230.230
PLAYER-COLOR: [240.240.240 225.45.45]
PLAYER-NAME:  ["White" "Red"]

SQUARE-SIZE: 76
GAP: 2
BOARD-SIZE: (8 * SQUARE-SIZE) + (7 * GAP)

; ---- board ----
; A board is a flat block of 64 cells, row by row: 1 = White, 2 = Red, 3 = empty.

EMPTY: 3

INIT-BOARD: [
    3 3 3 3 3 3 3 3
    3 3 3 3 3 3 3 3
    3 3 3 3 3 3 3 3
    3 3 3 2 1 3 3 3
    3 3 3 1 2 3 3 3
    3 3 3 3 3 3 3 3
    3 3 3 3 3 3 3 3
    3 3 3 3 3 3 3 3
]

; RAYS/:pos holds, for each direction, the squares walked outward from pos.
; Rays shorter than 2 are left out: they can never bracket a stone.
RAYS: copy []
repeat start-row 8 [
    repeat start-col 8 [
        square-rays: copy []
        foreach [drow dcol] [-1 -1  -1 0  -1 1  0 -1  0 1  1 -1  1 0  1 1] [
            ray: copy []
            row: start-row + drow
            col: start-col + dcol
            while [all [row >= 1 row <= 8 col >= 1 col <= 8]] [
                append ray (row - 1) * 8 + col
                row: row + drow
                col: col + dcol
            ]
            if 1 < length? ray [append/only square-rays ray]
        ]
        append/only RAYS square-rays
    ]
]


opponent: func [player] [3 - player]


flips-for: function [
    "Stones flipped if player moves to pos (assumed empty); empty block if the move is invalid"
    board player pos
] [
    flips: copy []
    other: 3 - player
    foreach ray pick RAYS pos [
        n: 0
        foreach i ray [
            cell: pick board i
            either cell = other [n: n + 1] [
                if all [cell = player n > 0] [append flips copy/part ray n]
                break
            ]
        ]
    ]
    flips
]


valid-moves: function [
    "Squares where player can move"
    board player
] [
    moves: copy []
    repeat pos 64 [
        if EMPTY = pick board pos [
            unless empty? flips-for board player pos [append moves pos]
        ]
    ]
    moves
]


count-stones: function [board player] [
    n: 0
    foreach cell board [if cell = player [n: n + 1]]
    n
]

; ---- computer player: negamax with alpha-beta, iteratively deepened until time runs out ----

INF: 1000000
WIN-SCALE: 1000             ; a decided game always outweighs any positional score

WEIGHTS: [
    100 -20  10   5   5  10 -20 100
    -20 -50  -2  -2  -2  -2 -50 -20
     10  -2   3   1   1   3  -2  10
      5  -2   1   0   0   1  -2   5
      5  -2   1   0   0   1  -2   5
     10  -2   3   1   1   3  -2  10
    -20 -50  -2  -2  -2  -2 -50 -20
    100 -20  10   5   5  10 -20 100
]
ONES: append/dup copy [] 1 64

; squares in the order the search tries them: best-looking first, for earlier cutoffs
ORDER: copy []
repeat pos 64 [append ORDER pos]
sort/compare ORDER func [a b] [(pick WEIGHTS a) > (pick WEIGHTS b)]

ENDGAME-EMPTIES: 12         ; from here on, judge positions by stone count alone

deadline: now/precise
eval-weights: WEIGHTS
last-depth: 0               ; depth the last search completed (for curiosity and tests)


evaluate: function [board player] [
    score: 0
    i: 0
    foreach cell board [
        i: i + 1
        if cell <> EMPTY [
            score: score + either cell = player [pick eval-weights i] [negate pick eval-weights i]
        ]
    ]
    score
]


negamax: function [
    "Score of board from player's point of view; plays and takes back moves on board itself"
    board player depth alpha beta passed?
] [
    if now/precise > deadline [throw/name 'timeout 'search]
    if depth = 0 [return evaluate board player]
    other: 3 - player
    best: negate INF
    moved?: no
    foreach pos ORDER [
        if EMPTY = pick board pos [
            flips: flips-for board player pos
            unless empty? flips [
                moved?: yes
                poke board pos player
                foreach i flips [poke board i player]
                score: negate negamax board other depth - 1 negate beta negate alpha no
                poke board pos EMPTY
                foreach i flips [poke board i other]
                if score > best [best: score]
                if best > alpha [alpha: best]
                if alpha >= beta [break]
            ]
        ]
    ]
    if moved? [return best]
    if passed? [
        ; neither side can move: the game is over
        return WIN-SCALE * ((count-stones board player) - (count-stones board other))
    ]
    negate negamax board other depth negate beta negate alpha yes
]


choose-move: function [
    "Best move found for player within THINK-TIME; none if there is no move"
    board player
    /extern deadline eval-weights last-depth
] [
    moves: random valid-moves board player      ; shuffled, so equal moves vary from game to game
    if empty? moves [return none]
    best: first moves
    if 1 = length? moves [return best]
    empties: count-stones board EMPTY
    eval-weights: either empties <= ENDGAME-EMPTIES [ONES] [WEIGHTS]
    other: 3 - player
    last-depth: 0
    deadline: now/precise + THINK-TIME
    catch/name [
        depth: 1
        while [depth <= empties] [
            work: copy board
            alpha: negate INF
            candidate: none
            foreach pos moves [
                flips: flips-for work player pos
                poke work pos player
                foreach i flips [poke work i player]
                score: negate negamax work other depth - 1 negate INF negate alpha no
                poke work pos EMPTY
                foreach i flips [poke work i other]
                if score > alpha [alpha: score candidate: pos]
            ]
            best: candidate
            last-depth: depth
            ; search the best move first next time round
            insert moves take find moves best
            depth: depth + 1
        ]
    ] 'search
    best
]

; ---- game state ----
; Faces follow these reactors through their react blocks; game code only changes state.

board:  make reactor! [square: copy INIT-BOARD]
status: make reactor! [text: "" color: TEXT-COLOR count-1: 2 count-2: 2 over?: no]
kinds:  make reactor! [kind-1: "Human" kind-2: "Computer"]

player: 1
notice?: no                 ; a forced-pass notice is on display
resume-at: now/precise      ; the computer waits until then before moving


computer?: func [who] ["Computer" = either who = 1 [kinds/kind-1] [kinds/kind-2]]


announce: does [
    status/color: pick PLAYER-COLOR player
    status/text: rejoin [
        pick PLAYER-NAME player
        either computer? player [" is thinking..."] ["'s turn"]
    ]
    resume-at: now/precise + MOVE-DELAY
]


end-game: func [/local n1 n2] [
    n1: status/count-1
    n2: status/count-2
    status/over?: yes
    case [
        n1 > n2 [status/color: PLAYER-COLOR/1  status/text: rejoin ["White wins " n1 " to " n2]]
        n2 > n1 [status/color: PLAYER-COLOR/2  status/text: rejoin ["Red wins " n2 " to " n1]]
        true    [status/color: TEXT-COLOR      status/text: rejoin ["It's a tie, " n1 " all"]]
    ]
]


advance: func [
    "After a move: hand the turn over, announce a forced pass, or end the game"
    /local other
] [
    other: opponent player
    case [
        not empty? valid-moves board/square other [
            player: other
            announce
        ]
        not empty? valid-moves board/square player [
            status/color: pick PLAYER-COLOR other
            status/text: rejoin [pick PLAYER-NAME other " has no move and must pass"]
            notice?: yes
            resume-at: now/precise + PASS-DELAY
        ]
        true [end-game]
    ]
]


play-move: func [
    "Current player moves to pos, which must be a valid move"
    pos /local new flips
] [
    flips: flips-for board/square player pos
    new: copy board/square
    poke new pos player
    foreach i flips [poke new i player]
    board/square: new               ; one assignment, one round of reactions
    status/count-1: count-stones new 1
    status/count-2: count-stones new 2
    advance
]


click-square: func [pos] [
    if any [status/over? notice? computer? player] [exit]
    if EMPTY <> pick board/square pos [exit]
    if empty? flips-for board/square player pos [exit]
    play-move pos
]


tick: func [
    "Timer: clears a pass notice when it has been up long enough, and moves for the computer"
    /local pos
] [
    if any [status/over? now/precise < resume-at] [exit]
    if notice? [
        notice?: no
        announce
        exit
    ]
    if computer? player [
        pos: choose-move board/square player
        if pos [play-move pos]
    ]
]


new-game: does [
    board/square: copy INIT-BOARD
    status/count-1: 2
    status/count-2: 2
    status/over?: no
    notice?: no
    player: 1
    announce
]


toggle-kind: func [who /local kind] [
    kind: either computer? who ["Human"] ["Computer"]
    either who = 1 [kinds/kind-1: kind] [kinds/kind-2: kind]
    unless any [status/over? notice?] [announce]
]

; ---- interface ----

STONE-RADIUS: to integer! SQUARE-SIZE * 0.4
STONE-CENTER: as-pair to integer! SQUARE-SIZE / 2 to integer! SQUARE-SIZE / 2
STONE-DRAW: reduce [
    compose [anti-alias on pen (PLAYER-COLOR/1) fill-pen (PLAYER-COLOR/1) circle (STONE-CENTER) (STONE-RADIUS)]
    compose [anti-alias on pen (PLAYER-COLOR/2) fill-pen (PLAYER-COLOR/2) circle (STONE-CENTER) (STONE-RADIUS)]
    []
]


paint-square: func [face cell /local stone] [
    stone: pick STONE-DRAW cell
    unless same? face/draw stone [face/draw: stone]
]


init-window: function [] [
    half: to integer! BOARD-SIZE - 20 / 2
    button-width: to integer! BOARD-SIZE - 30 / 4
    window: compose/deep [
        title "Othello"
        backdrop (BG-COLOR)
        origin 16x12
        style btn: base (as-pair button-width 36) (BUTTON-COLOR) font-color (TEXT-COLOR) font-size 11 bold

        text (as-pair BOARD-SIZE 34) center bold font-size 16 font-color (TEXT-COLOR)
            react [face/text: status/text face/font/color: status/color]
        return
        space 20x8
        text (as-pair half 24) right bold font-size 12 font-color (PLAYER-COLOR/1)
            react [face/text: rejoin ["White: " status/count-1]]
        text (as-pair half 24) left bold font-size 12 font-color (PLAYER-COLOR/2)
            react [face/text: rejoin ["Red: " status/count-2]]
        return
        space (as-pair GAP GAP)
    ]

    ; every square is its own little actor: it knows its position, paints itself
    ; from the board, and reports clicks
    repeat pos 64 [
        append window compose/deep [
            base (as-pair SQUARE-SIZE SQUARE-SIZE) (SQUARE-COLOR)
                react [paint-square face pick board/square (pos)]
                on-down [click-square (pos)]
        ]
        if pos % 8 = 0 [append window 'return]
    ]

    append window [
        pad 0x10
        space 10x10
        btn react [face/text: rejoin ["White: " kinds/kind-1]] on-down [toggle-kind 1]
        btn react [face/text: rejoin ["Red: " kinds/kind-2]] on-down [toggle-kind 2]
        btn "New Game" on-down [new-game] rate 10 on-time [tick]
        btn "Quit" on-down [unview]
    ]
    window
]

; ---- main ----

random/seed now/precise
new-game
view init-window
