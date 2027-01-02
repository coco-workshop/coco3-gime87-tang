#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
"""Bring-up test T5: makes the files that are built from others, in the folder given. Used by build.sh and by t5_sim.py.
  t5rom.hex      t5rom.asm with the test programs of fpga/test/gtiming behind it (needs lwasm)
  mc6809i.v      Greg Miller's core (MC6809= its folder) clocked by the core's clock with enables, instead of by E and Q themselves
  gime_tang_top.v  the core's top with the data pins split into in and out (there are no pins here) and its clock brought out
  files.txt      all the Verilog files"""
import math, os, re, subprocess, sys
B = os.path.dirname(os.path.abspath(__file__)); G = os.path.dirname(os.path.dirname(B))
PROGRAMS = 'GPARITY GRASTER GRASTER2 GPALGAP3 GPALGAP6 GPALGAP7 GSCR1 GSCR2 GSCR6 GVPOS GTURBO'.split()   # GTURBO is ours for T5: gturbo.asm here
# SET=sound: gsound.asm instead, one program that shows seven screens, with the virtual sound cartridges in the core; SET=match: gmatch.asm the same way
MOD = os.environ.get('SET') == 'mod'
SOUND = os.environ.get('SET') in ('sound', 'match')
if SOUND: PROGRAMS = ['GSOUND'] * 7

NOCARTS = '.ENABLE_ORCHESTRA90(0), .ENABLE_PSG(0), .ENABLE_GMC(0), .ENABLE_SYM12(0)'

# SET=enhanced: the enhanced modes instead (docs/ENHANCED-MODES.md): genh.asm for screens 1-7, 9, 11 and 12, genh8.asm, genh13.asm, and gturbo.asm as changed below
# SET=modes: the modes added after those: SCREENS gives each screen its SC in genh.asm (25: gturbo.asm under a 640-dot picture)
# SET=text: those of 2026-12-31: 210 lines (genh.asm), 450-line text, the enhanced font, semigraphics 6, and the registers read back with the memory window (gtext.asm)
# SET=border, SET=border2: the full-border modes (genh.asm); SET=btext: its text (gtext.asm)
# SET=tv: artifact colours in PMODE 4 and $FF98 bits 5 and 4, and scanlines (gtv.asm, two screens of genh.asm). On screens 2-5 S1 is no key: it goes through the four strengths
# SET=long: rows of 704 bytes, read four words at a time: fine patterns, all the colours (genh.asm), and gturbo.asm under such a picture
# SET=double: two rows of 352 bytes a line, 704 x 480 in 16 colours and 352 x 480 in 256 (genh.asm), and gturbo.asm under such a picture
# SET=pointer: the trial of one sprite (docs/proposals/sprites.md, step 2) running over the cards and over four of these pictures
# SET=samples: the trial of the sample player (docs/proposals/sample-player.md, step 2) under two of these pictures and under gturbo.asm with a 640-dot picture
# SET=text2: text in 16 colours, and fonts loaded by the program (gtext2.asm)
# SET=mod: modplay.asm, a player for the MOD song $SONG names. It comes from a memory in the FPGA (up to about 54,000 bytes), or with FLASH=1 from the Tang's flash chip at $200000; no song is part of this project
# SET=menu: three of the border screens with the setup menu's box over them. S1 is no key here: it goes from no box to the message, the three pages and back
TEXT2 = os.environ.get('SET') == 'text2'; MENU = os.environ.get('SET') == 'menu'; SAMPLES = os.environ.get('SET') == 'samples'; POINTER = os.environ.get('SET') == 'pointer'; TV = os.environ.get('SET') == 'tv'; DOUBLE = os.environ.get('SET') == 'double'; LONG = os.environ.get('SET') == 'long'; MODES = os.environ.get('SET') == 'modes'; BTEXT = os.environ.get('SET') == 'btext'; TEXT = BTEXT or os.environ.get('SET') == 'text'; BORDER2 = os.environ.get('SET') == 'border2'; BORDER = BORDER2 or MENU or os.environ.get('SET') == 'border'; ENH = TEXT2 or POINTER or SAMPLES or MODES or LONG or DOUBLE or TV or TEXT or BORDER or os.environ.get('SET') == 'enhanced'
SCREENS = dict(enumerate([91, 92] if TEXT2 else [71, 3, 23, 43] if POINTER else [3, 25, 71] if SAMPLES else [21, 22, 23, 24, 25] if MODES else [36, 37] if BTEXT else [31, 32, 33, 34, 35] if TEXT else list(range(51, 58)) if BORDER2 else [52, 43, 57] if MENU else [41, 42, 43] if BORDER else [61, 62, 3, 64, 23] if TV else [58, 59, 60] if LONG else [71, 72, 73] if DOUBLE else range(1, 14), 1)) if ENH else {}
if ENH: PROGRAMS = ['GENH%d' % i for i in SCREENS]
if MOD: PROGRAMS = ['MODPLAY']
CARDS = {                                   # what each card says: title, then lines
 1: ('256 COLOURS, 160 DOTS', '16 X 16 CELLS, ONE FOR EACH COLOUR, IN THE COLOURS THE CORE STARTS WITH.', 'DOWN: MORE AND MORE RED. ACROSS: FOUR STEPS OF GREEN, FOUR OF BLUE IN EACH.', 'EVERY SECOND ROW HAS MORE GREEN THAN THE ONE ABOVE IT.', 'TOP LEFT BLACK, BOTTOM RIGHT WHITE.'),
 2: ('256 COLOURS, 256 DOTS', 'THE SAME CHART AS SCREEN 1, A LITTLE NARROWER: WIDE BORDERS LEFT AND RIGHT.', 'EVERY CELL IS 16 DOTS WIDE.'),
 3: ('256 COLOURS, 320 DOTS', 'THE SAME CHART AS SCREEN 1, AND THE SAME WIDTH.', 'EVERY CELL IS 20 DOTS WIDE.'),
 4: ('320 DOTS: HOW SHARP?', 'EIGHT BANDS IN A WHITE FRAME, FROM THE TOP:', '1  BLACK AND WHITE DOTS IN TURN          2  TWO AND TWO', '3  BLACK AND WHITE LINES IN TURN         4  A FINE CHECK', '5  ONE WHITE DOT IN EIGHT                6  RED, GREEN, BLUE AND WHITE DOTS', '7  SLANTED LINES                         8  COLOURS 0 TO 255, THEN 0 TO 63', 'IT MUST STAND PERFECTLY STILL.'),
 5: ('12-BIT COLOUR', 'RED, GREEN, BLUE AND GREY. EACH TWICE:', 'ABOVE IN 16 STEPS, THE ENHANCED PALETTE. BELOW IN 4 STEPS, AS ON A GIME.'),
 6: ('MOVING COLOURS', 'A RAINBOW OF DIAMONDS RUNNING INWARDS OR OUTWARDS, SMOOTHLY.', 'THE PICTURE IN MEMORY DOES NOT CHANGE, ONLY ITS 256 COLOURS, ALL OF THEM', 'IN EVERY FRAME.'),
 7: ('SCROLLING, 256 DOTS', 'THE CHART OF SCREEN 2 MOVING SIDEWAYS, 2 DOTS A FRAME, WITHOUT A GAP.'),
 8: ('80-COLUMN TEXT ABOVE, 320 DOTS IN 256 COLOURS BELOW', 'ONE RED LINE BETWEEN, THE BORDER COLOUR: THE FIRST LINE OF A WIDE MODE.', 'NOTHING MAY FLICKER OR JUMP.'),
 9: ('THE LOCK', 'TWO SECONDS THE CHART OF SCREEN 3, TWO SECONDS ONE FLAT COLOUR, IN TURN.', 'FLAT: LOCKED. THE SAME SETTINGS THEN SHOW WHAT A GIME87 SHOWS.'),
 11: ('16 COLOURS, 640 DOTS', 'EIGHT BANDS IN A WHITE FRAME, FROM THE TOP:', '1, 2  SIXTEEN BARS, BLACK TO WHITE', '3  BLACK AND WHITE DOTS IN TURN          4  TWO AND TWO', '5  A FINE CHECK                          6  ONE WHITE DOT IN EIGHT', '7  RED, GREEN, BLUE AND WHITE DOTS       8  SLANTED LINES', 'IT MUST STAND PERFECTLY STILL.'),
 12: ('16 COLOURS, 512 DOTS', 'THE SAME AS SCREEN 11, A LITTLE NARROWER: WIDE BORDERS LEFT AND RIGHT.', 'IT MUST STAND PERFECTLY STILL.'),
 13: ('SEMIGRAPHICS 8, 12 AND 24', 'S1 GOES FROM THIS CARD TO SG8, SG12, SG24 AND BACK HERE. EACH SHOWS:', 'ITS NAME AT THE TOP, IN WHOLE LETTERS.', 'LEFT: STRIPES IN EIGHT COLOURS. RIGHT: SLOPING LINES OF BLOCKS.', 'THE STRIPES AND BLOCKS GET THINNER: 3 LINES, 2 LINES, 1 LINE.')}
if MODES:
    FINE = ('EIGHT BANDS IN A WHITE FRAME, FROM THE TOP:', '1  BLACK AND WHITE DOTS IN TURN          2  TWO AND TWO', '3  BLACK AND WHITE LINES IN TURN         4  A FINE CHECK', '5  ONE WHITE DOT IN EIGHT                6  RED, GREEN, BLUE AND WHITE DOTS', '7  SLANTED LINES                         8  COLOURS 0 TO 255', 'IT MUST STAND PERFECTLY STILL.')
    CARDS = {1: ('256 COLOURS, 512 DOTS',) + FINE, 2: ('256 COLOURS, 640 DOTS',) + FINE,
     3: ('450 LINES, 640 DOTS IN 16 COLOURS', 'SEVEN BANDS IN A WHITE FRAME, FROM THE TOP:', '1  BLACK AND WHITE LINES IN TURN         2  A FINE CHECK', '3  SLANTED LINES, SMOOTH, NOT JAGGED     4  SINGLE DOTS, FAR APART', '5  EVERY LINE ANOTHER COLOUR             6  BARS IN 16 COLOURS', '7  A CHECK OF TWO DOTS BY TWO LINES', 'IT MUST STAND PERFECTLY STILL.'),
     4: ('450 LINES, 320 DOTS IN 256 COLOURS', 'SEVEN BANDS IN A WHITE FRAME, FROM THE TOP:', '1  BLACK AND WHITE LINES IN TURN         2  A FINE CHECK', '3  SLANTED LINES, SMOOTH, NOT JAGGED     4  EVERY LINE ANOTHER COLOUR', '5, 6  ALL 256 COLOURS                    7  SINGLE DOTS, FAR APART', 'IT MUST STAND PERFECTLY STILL.')}
if TEXT: CARDS = {
 1: ('210 LINES, 320 DOTS IN 256 COLOURS', 'NINE BANDS IN A WHITE FRAME ONE DOT WIDE, FROM THE TOP:', '1  BLACK AND WHITE DOTS IN TURN          2  TWO AND TWO', '3  BLACK AND WHITE LINES IN TURN         4  A FINE CHECK', '5  ONE WHITE DOT IN EIGHT                6  RED, GREEN, BLUE AND WHITE DOTS', '7  SLANTED LINES                         8  ALL 256 COLOURS', '9  A FINE CHECK, LESS HIGH', 'ALL FOUR SIDES OF THE FRAME MUST SHOW. IT MUST STAND PERFECTLY STILL.'),
 2: ('80 X 50 AND 80 X 56 LETTERS, 450 LINES', 'S1: 50 ROWS. S1: 56 ROWS. S1: THIS CARD.', 'EVERY ROW HAS ITS NUMBER AT BOTH ENDS AND A COLOUR OF ITS OWN.', 'THE LETTERS ARE HALF AS HIGH AS HERE, AND WHOLE.', '56 ROWS: TWO LINES OF ROW 57 SHOW AT THE BOTTOM.'),
 3: ('THE ENHANCED FONT', 'S1: ALL 256 CHARACTERS, BOXES AND BARS. ALL LINES JOIN, WITHOUT GAPS.', 'S1: THE SAME BYTES WITH THE FONT OFF, LETTERS WHERE THE GRAPHICS WERE.', 'S1: THE FONT IN 80 X 50, THE PAGE TWICE.     S1: THIS CARD.'),
 4: ('SEMIGRAPHICS 6', 'S1: BLUE AND RED. S1: MAGENTA AND ORANGE. S1: WITHOUT IT, FOUR BLOCKS', 'IN EIGHT COLOURS FROM THE SAME BYTES. S1: THIS CARD.', 'FROM THE TOP: LETTERS, LOWER CASE TOO; THE 64 PATTERNS IN BOTH COLOURS;', 'A FRAME WITH A ZIGZAG LINE, WITHOUT GAPS.'),
 5: ('REGISTERS READ BACK, AND THE MEMORY WINDOW', 'TESTED WITHOUT END AT ALL THREE SPEEDS IN TURN. GREEN BORDER: ALL RIGHT.', ' ', 'BLOCKS TESTED (HEX)', 'WRONG IN THE WINDOW', 'WRONG REGISTERS', 'S1: WRITES ONE BYTE WRONG ON PURPOSE: RED, 1 WRONG. S1: FROM 0.')}
if BTEXT: CARDS = {
 1: ('TEXT WITH THE FULL BORDER', 'S1: 88 X 60 LETTERS. S1: 88 X 30, THE FIRST 30 OF THE SAME ROWS.', 'S1: 44 X 30, LETTERS TWICE AS WIDE. S1: THIS CARD.', 'NARROW RED STRIPS LEFT AND RIGHT, NO BORDER ABOVE AND BELOW.', 'EVERY ROW HAS ITS NUMBER AT BOTH ENDS AND A COLOUR OF ITS OWN.', 'LAST ROW: 60, THEN 30, THEN 30, EACH WHOLE. IT MUST STAND PERFECTLY STILL.'),
 2: ('THE ENHANCED FONT WITH THE FULL BORDER', 'S1: 88 X 30. S1: 88 X 60, THE SAME PAGE TWICE, HALF AS HIGH. S1: 44 X 30.', 'A DOUBLE LINE RUNS ROUND THE VERY EDGE OF EACH PAGE, WITHOUT GAPS.', 'NOTE ANY SIDE YOUR MONITOR HIDES. S1: THIS CARD.')}
if BORDER: CARDS = {
 1: ('FULL BORDER: 352 X 240 DOTS, 16 COLOURS', 'NARROW RED STRIPS LEFT AND RIGHT, NO BORDER ABOVE AND BELOW.', 'A WHITE FRAME ONE DOT WIDE: ALL FOUR SIDES SHOULD SHOW. IF YOUR MONITOR', 'HIDES SOME, NOTE WHICH.', 'A GRID OF 16 X 16 SQUARES, 22 ACROSS AND 15 DOWN. BARS IN 16 COLOURS.', 'FINE: DOTS IN TURN, LINES IN TURN, A CHECK, SLANTED LINES.', 'IT MUST STAND PERFECTLY STILL.'),
 2: ('FULL BORDER: 176 X 240 DOTS, 256 COLOURS', '16 X 16 CELLS, ONE FOR EACH COLOUR, BLACK TOP LEFT, WHITE BOTTOM RIGHT.', 'THE SAME NARROW RED STRIPS LEFT AND RIGHT.'),
 3: ('FULL BORDER, SCROLLING', 'TILES OF 16 X 16 DOTS RUNNING TO THE LEFT, 4 DOTS A FRAME, WITHOUT A GAP', 'OR A JUMP, FROM ONE EDGE TO THE OTHER.')}
if BORDER2:
    SAME = ('RED STRIPS LEFT AND RIGHT, NO BORDER ABOVE AND BELOW.', 'IN A WHITE FRAME: A GRID, BARS, EVERY OTHER DOT, EVERY OTHER LINE, A', 'FINE CHECK, SLANTED LINES, THE GRID AGAIN.', 'IT MUST STAND PERFECTLY STILL.')
    CARDS = {i: ('FULL BORDER: ' + t,) + SAME for i, t in ((1, '704 X 240 DOTS, 16 COLOURS'), (3, '704 X 240 DOTS, 4 COLOURS'), (4, '352 X 240 DOTS, 4 COLOURS'), (5, '704 X 240 DOTS, 2 COLOURS'))}
    CARDS[2] = ('FULL BORDER: 352 X 240 DOTS, 256 COLOURS', 'THE SAME RED STRIPS LEFT AND RIGHT.', '16 X 16 CELLS, ONE FOR EACH COLOUR, BLACK TOP LEFT, WHITE BOTTOM RIGHT.')
    CARDS.update({i: ('FULL BORDER: ' + t,) + SAME[:2] + ('FINE CHECK, SLANTED LINES; THEN MOST OF IT ONCE MORE.', 'EVERY LINE IS HALF AS HIGH.') + SAME[3:] for i, t in ((6, '352 X 480 DOTS, 16 COLOURS'), (7, '704 X 480 DOTS, 4 COLOURS'))})
if MENU: CARDS = {i: ('THE SETUP MENU OVER ' + t, 'THIS CARD GOES AWAY BY ITSELF. S1, AT ANY TIME, GOES THROUGH:', 'THE MESSAGE, THE PAGES SOUND, VIDEO AND SYSTEM, AND NO BOX AGAIN.', 'THE PICTURE ROUND THE BOX MUST NOT MOVE, FLICKER OR CHANGE.', 'NOTHING IN THE MENU WORKS YET.')
    for i, t in ((1, '256 COLOURS'), (2, 'A SCROLLING PICTURE'), (3, '480 LINES'))}
if LONG: CARDS = {
 1: ('FULL BORDER: 704 X 240 DOTS, 256 COLOURS', 'RED STRIPS LEFT AND RIGHT, NO BORDER ABOVE AND BELOW.', 'TEN BANDS IN A WHITE FRAME ONE DOT WIDE, FROM THE TOP:', '1  BLACK AND WHITE DOTS IN TURN          2  TWO AND TWO', '3  BLACK AND WHITE LINES IN TURN         4, 9  A FINE CHECK', '5  ONE WHITE DOT IN EIGHT                6  RED, GREEN, BLUE AND WHITE DOTS', '7, 10  SLANTED LINES                     8  ALL 256 COLOURS', 'IT MUST STAND PERFECTLY STILL.'),
 2: ('FULL BORDER: 704 X 240 DOTS, 256 COLOURS', 'THE SAME RED STRIPS LEFT AND RIGHT.', '16 X 16 CELLS, ONE FOR EACH COLOUR, BLACK TOP LEFT, WHITE BOTTOM RIGHT.', 'EVERY CELL IS 44 DOTS WIDE.')}
if DOUBLE: CARDS = {
 1: ('FULL BORDER: 704 X 480 DOTS, 16 COLOURS', 'RED STRIPS LEFT AND RIGHT, NO BORDER ABOVE AND BELOW.', 'IN A WHITE FRAME: A GRID, BARS, EVERY OTHER DOT, EVERY OTHER LINE, A', 'FINE CHECK, SLANTED LINES; THEN MOST OF IT ONCE MORE.', 'EVERY LINE IS HALF AS HIGH.', 'IT MUST STAND PERFECTLY STILL.'),
 2: ('FULL BORDER: 352 X 480 DOTS, 256 COLOURS', 'THE SAME RED STRIPS. EIGHT BANDS IN A WHITE FRAME, FROM THE TOP:', '1  EVERY OTHER LINE       2  A FINE CHECK         3  SLANTED LINES', '4  A COLOUR FOR EACH LINE                        5, 6  ALL 256 COLOURS', '7, 8  SINGLE DOTS, ONE IN EIGHT', 'EVERY LINE IS HALF AS HIGH. IT MUST STAND PERFECTLY STILL.')}
if SAMPLES: CARDS = {i: ('SAMPLES FROM RAM, UNDER ' + t, 'EIGHT NOTES OVER AND OVER, ABOUT ONE SECOND A ROUND, OVER HDMI.', 'GIME-TANG PLAYS THEM BY ITSELF: 32,000 SAMPLES A SECOND FROM RAM.', 'NO CRACKLE, NO GAP, THE SAME ON THE CARD AND ON THE PICTURE.', 'THE PICTURE MUST STAND PERFECTLY STILL.')
    for i, t in ((1, '320 DOTS, 256 COLOURS'), (3, '704 X 480 DOTS, 16 COLOURS'))}
if TEXT2: CARDS = {
 1: ('TEXT IN 16 COLOURS', 'S1: 16 LETTER COLOURS ACROSS, 16 BACKGROUNDS DOWN, EVERY PAIR.', 'WHERE BOTH ARE THE SAME THE LETTERS CANNOT BE SEEN. NO LINES UNDER LETTERS.', 'S1: THE SAME BYTES WITHOUT IT: 8 AND 8 COLOURS, HALF OF THE LETTERS', 'UNDERLINED. S1: IN 16 COLOURS AGAIN, 50 ROWS, HALF AS HIGH.'),
 2: ('FONTS LOADED BY THE PROGRAM', 'S1: FONT 1, BOLD. S1: FONT 2, SLANTED. THE SAME PAGE.', 'S1: BOTH ON ONE SCREEN, AND A BAND OF LETTERS MOVING TO THE LEFT,', 'ONE DOT A FRAME: FONT 2 IS LOADED AGAIN FOR EVERY FRAME.', 'THE BAND MUST RUN SMOOTHLY, WITHOUT TORN OR HALF LETTERS.', 'NOTHING ELSE MAY MOVE OR FLICKER.')}
if POINTER:
    SAME = ('A POINTER RUNS OVER THIS CARD AND OVER THE PICTURE, AND OFF THE EDGES:', 'A WHITE ARROW WITH A BLACK EDGE, THE SAME SIZE AND SHAPE EVERYWHERE.', 'IT MUST RUN SMOOTHLY, WITHOUT TEARING, AND LEAVE NOTHING BEHIND.')
    CARDS = {i: ('A POINTER OVER ' + t,) + SAME + (l,) for i, t, l in ((1, '704 X 480 DOTS, 16 COLOURS', 'THE PICTURE UNDER IT MUST STAND PERFECTLY STILL.'), (2, '320 DOTS, 256 COLOURS', 'THE PICTURE UNDER IT MUST STAND PERFECTLY STILL.'),
        (3, '640 X 450 DOTS, 16 COLOURS', 'THE PICTURE UNDER IT MUST STAND PERFECTLY STILL.'), (4, 'A SCROLLING PICTURE', 'THE TILES RUN TO THE LEFT, 4 DOTS A FRAME, WITHOUT A GAP OR A JUMP.'))}
if TV:
    SCAN = 'S1: 25, 50, 75 % AND OFF AGAIN. LEDS 5 AND 6 COUNT ALONG.'
    CARDS = {1: ('ARTIFACT COLOURS: PMODE 4, AS ON A TV', 'S1: NORMAL. TOP BAND ORANGE ON THE LEFT, BLUE ON THE RIGHT.', 'S1: $FF98 BIT 5. BLUE AND ORANGE CHANGE PLACES, EVERYWHERE.', 'S1: $FF98 BIT 4. BLACK AND WHITE, FINE DOTS AND LINES.', 'S1: THIS CARD.', 'BLACK AND WHITE AREAS STAY AS THEY ARE IN ALL THREE.'),
     2: ('SCANLINES OVER 80-COLUMN TEXT', SCAN, 'THIS PAGE STAYS. CAN YOU STILL READ IT WELL?', 'LOOK AT THE BORDER: ARE THE DARK LINES ALL THE SAME, OR DO SOME LOOK', 'THICKER, IN WIDE BANDS? ALSO TRY 4:3, 16:9 AND FULL ON THE MONITOR.', 'THE QUICK BROWN FOX JUMPS OVER THE LAZY DOG. 0123456789'),
     3: ('SCANLINES OVER 320 DOTS IN 256 COLOURS', 'THIS CARD GOES AWAY BY ITSELF.', SCAN, 'THE COLOURS GET DARKER, NOT DIFFERENT.'),
     4: ('ARTIFACT COLOURS AND SCANLINES TOGETHER', 'THIS CARD GOES AWAY BY ITSELF.', SCAN, 'THE PICTURE OF SCREEN 1, AS AN OLD TV WOULD SHOW IT.'),
     5: ('SCANLINES STAY OUT OF THE 450-LINE MODES', 'THIS CARD GOES AWAY BY ITSELF.', SCAN, 'ON THIS CARD S1 WORKS. ON THE PICTURE S1 MUST CHANGE NOTHING:', 'EVERY LINE THERE IS A LINE OF ITS OWN.')}
def tv_picture():
    """PMODE 4, 256 x 192, one bit a dot: 16 rows for a label, then bands. Returns the rows and three labels"""
    t = open(G + '/rtl/gime87_font.vh').read(); v = 0
    for x in re.findall(r"320'h([0-9a-f]{80})", t): v = v << 320 | int(x, 16)
    def text(s, wide):                                                 # letters of 5 x 8 dots, 6 apart; wide: every dot 2 x 2, so a letter is all black and white pairs
        R = [[0] * 256 for _ in range(8 * wide)]; x0 = (256 - len(s) * 6 * wide) // 2 & ~1
        for i, c in enumerate(s):
            for y in range(8):
                for x in range(5):
                    if v >> ((ord(c) * 8 + y) * 5 + 4 - x) & 1:
                        for a in range(wide):
                            for b in range(wide): R[y * wide + a][x0 + (i * 6 + x) * wide + b] = 1
        return R
    lab = [[[0] * 256] * 2 + text(s, 2)[:14] for s in ('NORMAL', 'BIT 5: SWAPPED', 'BIT 4: NO COLOUR')]; P = [r[:] for r in lab[0]] + [[0] * 256 for _ in range(4)]
    P += [[(x + 1 & 1) if x < 128 else x & 1 for x in range(256)] for _ in range(28)] + [[0] * 256 for _ in range(4)]
    P += [[(0x00, 0xff, 0xaa, 0x55, 0xcc, 0x33, 0x88, 0x22)[x // 32] >> 7 - x % 8 & 1 for x in range(256)] for _ in range(28)] + [[0] * 256 for _ in range(4)]
    P += text('SMALL LETTERS GET COLOURED EDGES, AS ON A', 1) + [[0] * 256] * 2 + text('TV. 0123456789 THE QUICK BROWN FOX JUMPS', 1) + [[0] * 256 for _ in range(4)]
    for y in range(40): P.append([int((x + y) % 16 == 0) if x < 88 else int((x - 2 * y) % 12 < 2) if x < 168 else (x & 1 if (x - 212) ** 2 / 4 + (y - 20) ** 2 < 130 else x + 1 & 1) if (x - 212) ** 2 / 4 + (y - 20) ** 2 < 390 else 0 for x in range(256)])
    P += [[0] * 256 for _ in range(4)]; P += [[int(x // (1 << y // 7) % 2) for x in range(256)] for y in range(192 - len(P))]; assert len(P) == 192
    return [[bytes(int(''.join(map(str, r[i:i + 8])), 2) for i in range(0, 256, 8)) for r in p] for p in [P] + lab]
def font_page():
    """25 rows of 80 characters with attributes: the 256 characters on the left, boxes, blocks and bars on the right, in the codes of fpga/font/glyphs.txt"""
    P = [[(32, 0)] * 80 for _ in range(25)]
    def put(y, x, t, a=0):
        for i, c in enumerate(t if isinstance(t, (bytes, list)) else t.encode('cp437')): P[y][x + i] = (c, a)
    put(0, 4, '0 1 2 3 4 5 6 7 8 9 A B C D E F', 0x18)
    for r in range(16):
        put(r + 1, 1, '%X' % r, 0x18)
        for c in range(16): put(r + 1, 4 + 2 * c, [r * 16 + c])
    L = ['╔════════════╦═══════════╗', '║ Double     ║ line      ║', '╠════════════╬═══════════╣', '║            ║           ║', '╚════════════╩═══════════╝', '┌────────────┬───────────┐', '│ Single     │ line      │', '├────────────┼───────────┤', '│            │           │', '└────────────┴───────────┘']
    for i, t in enumerate(L): put(i, 41, t, 0x08 if i < 5 else 0x10)
    put(0, 69, [0x84] + [0xc4] * 8 + [0x85], 0x20); put(1, 69, '│ Round  │', 0x20); put(2, 69, '│        │', 0x20); put(3, 69, '│        │', 0x20); put(4, 69, [0x87] + [0xc4] * 8 + [0x86], 0x20)
    for i in range(4): put(5 + i, 69, '░░░▒▒▒▓▓▓█', 0x28)
    for i in range(8): put(11 + i, 41, '█' * (3 * i + 2) + '', 8 * i); put(11 + i, 43 + 3 * i, [[0xa6, 0xa7, 0xa8, 0xdd, 0xa9, 0xaa, 0xab, 0xdb][i]], 8 * i)
    up = [0xa0, 0xa1, 0xa2, 0xdc, 0xa3, 0xa4, 0xa5, 0xdb]
    for i in range(10):
        n = [3, 9, 17, 26, 31, 28, 20, 12, 6, 2][i]
        for y in range(4): v = min(max(n - 8 * y, 0), 8); put(18 - y, 69 + i, [up[v - 1] if v else 32], 0x08)
    for i in range(6): put(18 + i, 4, [0x96, 0x97] * 8 if i % 2 == 0 else [0x98, 0x99] * 8, 0x08); put(18 + i, 22, [0x9a, 0x9b] * 7 if i % 2 == 0 else [0x9b, 0x9a] * 7, 0x10)
    put(20, 41, 'Upright lines and shades must go on', 0); put(21, 41, 'from one row to the next.', 0)
    put(23, 41, [0x92, 32, 0x93, 32, 0x94, 32, 0x95, 32, 0x80, 0x81, 0x82, 0x83, 32, 0x88, 0x89, 0x8a, 0x8b, 32, 0x8c, 0x8d, 0x8e, 0x8f, 32, 0x90, 0x91, 32, 0xac, 0xad, 0xae], 0x30)
    return bytes(v for r in P for c, a in r for v in (c, a))
def font_page_b(w):
    """30 rows of 88 or 44 characters with attributes: a double line round the edge, the 256 characters, and with 88 the boxes, shades and bars of font_page()"""
    P = [[(32, 0)] * w for _ in range(30)]
    def put(y, x, t, a=0):
        for i, c in enumerate(t if isinstance(t, (bytes, list)) else t.encode('cp437')): P[y][x + i] = (c, a)
    put(0, 0, '╔' + '═' * (w - 2) + '╗', 0x18); put(29, 0, '╚' + '═' * (w - 2) + '╝', 0x18)
    for y in range(1, 29): put(y, 0, '║', 0x18); put(y, w - 1, '║', 0x18)
    f = font_page()
    if w == 88:
        for y in range(25):
            for x in range(79): P[y + 2][x + 4] = (f[(y * 80 + x) * 2], f[(y * 80 + x) * 2 + 1])
    else:
        for y in range(17):
            for x in range(36): P[y + 2][x + 3] = (f[(y * 80 + x) * 2], f[(y * 80 + x) * 2 + 1])
        put(20, 4, '44 x 30, 16 dots a letter', 0x10); put(22, 4, '░▒▓█' * 9, 0x28); put(23, 4, '░▒▓█' * 9, 0x28); put(25, 4, '┌──┬──┐ ╔══╦══╗', 0x08); put(26, 4, '└──┴──┘ ╚══╩══╝', 0x08)
    return bytes(v for r in P for c, a in r for v in (c, a))
def text2_pages(out):
    """80 x 25: t2page1 for each screen, t2page2, and two fonts made from the enhanced font: bold, and slanted; t2band: 16 letters that the last screen puts at $80-$8F of the slanted one, and the characters that belong there"""
    sys.path.insert(0, G + '/font'); import mkfont; N = mkfont.font(); F = [[mkfont.dots(N, c, r) for r in range(8)] for c in range(256)]
    def page(): return [[(32, 0)] * 80 for _ in range(50)]
    def put(P, y, x, t, a=0):
        for i, c in enumerate(t if isinstance(t, (bytes, list)) else t.encode('cp437')): P[y][x + i] = (c, a)
    save = lambda n, P, r: open(out + '/' + n, 'wb').write(bytes(v for q in P[:r] for c, a in q for v in (c, a)))
    at = lambda l, b: (b >> 3) << 7 | (l < 8) << 6 | (l & 7) << 3 | b & 7
    P = page(); W = at(15, 0); put(P, 0, 2, 'LETTER', W); put(P, 1, 2, 'BACK', W)
    for l in range(16): put(P, 1, 12 + 4 * l, '%X' % l, W)
    for b in range(16):
        put(P, 2 + b, 4, '%X' % b, W)
        for l in range(16): put(P, 2 + b, 10 + 4 * l, 'Agy%X' % l, at(l, b))
    for i, t in enumerate(('The quick brown fox jumps over the lazy dog. 0123456789',) * 5): put(P, 19 + i, 10, t, at(15 - i, 1 + i))
    for y in range(25): P[25 + y] = P[y]
    if SCREENS and 91 in SCREENS.values(): save('t2a.bin', P, 50)
    P = page()
    for r in range(16):
        put(P, r + 1, 1, '%X' % r, 0x18)
        for c in range(16): put(P, r + 1, 4 + 2 * c, [r * 16 + c])
    put(P, 0, 4, '0 1 2 3 4 5 6 7 8 9 A B C D E F', 0x18)
    T = ('The quick brown fox jumps', 'over the lazy dog.', '', 'PACK MY BOX WITH FIVE', 'DOZEN LIQUOR JUGS.', '', '0123456789 + - * / = ( )', '', '╔════════════════════╗', '║ Lines still join   ║', '╚════════════════════╝')
    for i, t in enumerate(T): put(P, 2 + i, 42, t, 8 * (i % 6))
    save('t2b.bin', P, 25); P = page()
    for i in range(9): put(P, 1 + i, 4, 'This line is in font 1.', 8 * (i % 6)); put(P, 1 + i, 40, 'And this one is in font 2.', 0x40 | 8 * (i % 6))
    put(P, 12, 4, 'Both in one line: ', 0x08)
    for i, t in enumerate('one two one two one two one two'.split()): put(P, 12, 24 + 4 * i, t, 0x40 if i % 2 else 0)
    for y in (15, 17, 19):
        for k in range(5): put(P, y, 16 * k, [0x80 + i for i in range(16)], 0x40 | 8 * ((y - 15) // 2 + 1))
    put(P, 22, 4, 'This line must not move.', 0x20); save('t2page2.bin', P, 25)
    low = range(128); bold = [[v | v >> 1 if c in low else v for v in F[c]] for c in range(256)]; slant = [[(v >> 1 if r < 3 else v << 1 & 255 if r > 4 else v) if c in low else v for r, v in enumerate(F[c])] for c in range(256)]
    open(out + '/t2band.bin', 'wb').write(bytes(v for c in b'GIME-TANG FONTS ' for v in F[c]) + bytes(v for c in range(0x80, 0x90) for v in slant[c]))
    open(out + '/t2fonts.bin', 'wb').write(bytes(v for f in (bold, slant) for c in f for v in c))
def sg6_page():
    vdg = lambda t: [ord(c) - 96 if 'a' <= c <= 'z' else ord(c) & 63 | 64 for c in t.ljust(32)]
    b = [v for t in ('SEMIGRAPHICS 6: 64 X 48 BLOCKS', 'letters stay, lower case too') for v in vdg(t)]; b += [0x80 | i for i in range(64)] + [0xc0 | i for i in range(64)]
    b += vdg(''); d = [0x80 | (0x40 if i % 32 >= 16 else 0) for i in range(9 * 32)]
    def dot(x, y): d[y // 3 * 32 + x // 2] |= 1 << 5 - 2 * (y % 3) - x % 2
    for x in range(64): dot(x, 0); dot(x, 26); k = x % 44; dot(x, 2 + (k if k < 23 else 44 - k))
    for y in range(27): dot(0, y); dot(63, y)
    return b + d
def split12(c):                              # a 12-bit colour as the two palette writes: high bits, then $80 + low bits
    f = lambda k: sum((c[i] >> k + 1 & 1) << 5 - i | (c[i] >> k & 1) << 2 - i for i in range(3)); return f(2), 0x80 | f(0)
def tables(out, n, sc):
    import colorsys
    S3 = [0, 2, 4, 6, 9, 11, 13, 15]; t = [('deftab', [(S3[i >> 5], S3[i >> 2 & 7], (i & 3) * 5) for i in range(256)])]
    if sc == 5: t.append(('ramptab', [tuple((v if b & 1 == 0 else (v >> 2) * 5) if b >> 1 in (k, 3) else 0 for k in range(3)) if i < 128 else (0, 0, 0) for i in range(256) for b, v in [(i >> 4, i & 15)]]))
    if sc == 6: t.append(('raintab', [tuple(round(15 * x) for x in colorsys.hsv_to_rgb(i / 128, 1, 1)) for i in range(256)]))
    open(out + '/genhtab.asm', 'w').write(''.join('%s\n' % a + ''.join(' fcb %d,%d\n' % split12(c) for c in v) for a, v in t))
    if n in CARDS:
        x = CARDS[n]; at = 1 if sc == 8 else 4; L = [(at, 'SCREEN %d   %s' % (n, x[0]))] + [(at + 2 + i * (1 if sc == 8 else 2), l) for i, l in enumerate(x[1:])] + [(9 if sc == 8 else 21, 'S2: NEXT SCREEN' + ('' if sc == 8 else '     S1: PICTURE / THIS CARD'))]
        if sc == 13: L[-1] = (21, 'S2: NEXT SCREEN     S1: SG8, SG12, SG24, THIS CARD')
        if MENU: L[-1] = (21, 'S2: NEXT SCREEN     S1: THE MENU')
        if TV: L[-1] = (21, 'S2: NEXT SCREEN     S1: ' + ('NEXT STEP' if sc == 61 else 'SCANLINES'))
        if TEXT2: L[-1] = (21, 'S2: NEXT SCREEN     S1: NEXT STEP')
        if TEXT and sc != 31: L[-1] = (21, 'S2: NEXT SCREEN' + ('     S1: NEXT STEP' if sc != 35 else ''))
        assert all(len(l) <= 77 for _, l in L), n; open(out + '/genhtext.asm', 'w').write(''.join(' fdb SCR+%d*160+4\n fcn "%s"\n' % l for l in L))

def sub(s, a, b, n=1):
    assert s.count(a) == n, (s.count(a), a); return s.replace(a, b)

def stress(s, w=320):
    """GTURBO under a 320-dot picture in 256 colours, or one of 640, of 704 or of 352 x 480: the picture shows first; S1: the results; S1: a wrong byte on purpose; S1: from 0, the picture"""
    s = sub(s, "        cmpa    #$38\n        blo     pg", "        cmpa    #$%02X            the picture lives from this page on\n        blo     pg" % (0x30 if w == 320 else 0x20))
    s = sub(s, "        lda     #$03            text, 8 lines a row\n", "        lbsr    unlock\n        ldu     #deftab\n        clrb\n        lbsr    load256\n        clr     $FFB0\n        lbsr    draw\n        lda     #$03            text, 8 lines a row\n")
    s = sub(s, "again   ldx     #blocks", "        lbsr    pict\nagain   ldx     #blocks")
    i = s.index("        inc     held\n        tst     pressed"); j = s.index("p8      lda     #4")
    s = s[:i] + """        inc     held
        inc     pressed
        lda     pressed
        cmpa    #1
        beq     text
        cmpa    #2
        bne     zero2
        inc     inject
down9   rts
zero2   ldd     #0
        std     blocks
        std     blocks+2
        std     wrong
        std     wrong+2
        std     switch
        std     switch+2
        clr     pressed
        lda     $FFE7
pict    ldd     #$PICMODE
        ldy     #$PICPAGE
        bra     setv
text    ldd     #$0315
        ldy     #$E400
setv    std     $FF98
        sty     $FF9D
        rts

""" + s[j:]
    s = sub(s, 'fcn     "GTURBO  RAM AND SPEED SWITCHES IN TURBO, UNDER A FULL PICTURE"', 'fcn     "RAM IN TURBO UNDER A %d-DOT PICTURE, 256 COLOURS"' % w).replace('$PICMODE', '$C007' if w == 320 else '$C05F' if w == 704 else '$C0D7' if w == 352 else '$C00F').replace('$PICPAGE', '$C000' if w == 320 else '$8000')
    s = sub(s, "zend    equ     *\n", "zend    equ     *\nW       equ     %d\nPPAGE   equ     $%02X\nLINES   equ     %d\nCELL    equ     %d\nPSTART  equ     0\nmkline  equ     chart\n        include \"genhlib.asm\"\n        include \"genhtab.asm\"\nlinebuf rmb     W\n" % (w, 0x30 if w == 320 else 0x20, *((240, 15) if w == 704 else (480, 16) if w == 352 else (192, 12))))
    if SAMPLES:                # a steady tone under it, and its late samples among the results
        s = sub(s, "        lbsr    draw\n", "        lbsr    draw\n        lbsr    sound\n")
        s = sub(s, '        include "genhtab.asm"\n', '        include "genhtab.asm"\n        include "genhsnd.asm"\nsine    includebin "sine64.bin"\nsmlate  fcb     0\n')
        s = sub(s, "        fdb     SCR+7*160+4\n", '        fdb     SCR+6*160+4\n        fcn     "SAMPLES TOO LATE"\n        fdb     SCR+7*160+4\n')
        s = sub(s, "        ldd     HW+1\n", "        lbsr    slate\n        stb     smlate\n        clra\n        ldy     #SCR+6*160+86\n        lbsr    p5\n        ldd     HW+1\n")
        s = sub(s, "        tst     over\n        beq     bord\n", "        tst     smlate\n        bne     red\n        tst     over\n        beq     bord\n")
    return s
def modplay(out):
    song = open(os.environ['SONG'], 'rb').read()
    open(out + '/song.hex', 'w').write(''.join('%02x\n' % b for b in song))
    T = [1712, 1616, 1525, 1440, 1357, 1281, 1209, 1141, 1077, 1017, 961, 907, 856, 808, 762, 720, 678, 640, 604, 570, 538, 508, 480, 453, 428, 404, 381, 360, 339, 320, 302, 285, 269, 254, 240, 226, 214, 202, 190, 180, 170, 160, 151, 143, 135, 127, 120, 113, 107, 101, 95, 90, 85, 80, 76, 71, 67, 64, 60, 57]
    t = 'finetab equ *\n'                                              # periods of 60 notes at each of the 16 finetunes: 0 to 7, then -8 to -1, in eighths of a half tone
    for f in range(16):
        k = f if f < 8 else f - 16; v = T if k == 0 else [round(1712 * 2 ** (-i / 12 - k / 96)) for i in range(60)]
        t += ''.join(' fdb ' + ','.join(map(str, v[i:i + 12])) + '\n' for i in range(0, 60, 12))
    open(out + '/modtab.asm', 'w').write(t)
    subprocess.run(['lwasm', '--format=decb', '-I', out, '-DXSIZE=%d' % len(song), '-DXSUM=%d' % (sum(song) & 65535), '-o', out + '/MODPLAY.BIN', B + '/modplay.asm'], check=True); return len(song)
def prep(out):
    out = os.path.abspath(out); os.makedirs(out, exist_ok=True); C = os.environ.get('COCOTANG', '/home/claude/src/CoCoTANG/fpga'); C = C[:-4] if C.endswith('/src') else C
    if SOUND: open(out + '/sine.bin', 'wb').write(bytes(round(128 + 127 * math.sin(i * math.pi / 32)) for i in range(64)))
    if SOUND:                                                          # GMATCH: a fuller wave, six harmonics
        w = [sum(math.sin(k * i * math.pi / 32) / k for k in range(1, 7)) for i in range(64)]; m = max(map(abs, w))
        open(out + '/organ.bin', 'wb').write(bytes(round(128 + 127 * v / m) for v in w))
    if MOD: songlen = modplay(out)
    elif ENH:
        vdg = lambda t: ','.join(str(ord(c) | 0x40 if ord(c) < 0x60 else ord(c)) for c in t.ljust(32))   # the CoCo 1/2 screen's codes, dark on light
        open(out + '/genh13t.asm', 'w').write(''.join('%s fcb %s\n' % (l, vdg(t)) for l, t in (('', 'SG8   64 ROWS OF 3 LINES'), ('t12', 'SG12  96 ROWS OF 2 LINES'), ('t24', 'SG24  192 ROWS OF 1 LINE'))))
        if TEXT: open(out + '/gfont.bin', 'wb').write(font_page()); open(out + '/gfont88.bin', 'wb').write(font_page_b(88)); open(out + '/gfont44.bin', 'wb').write(font_page_b(44)); open(out + '/gsg6.asm', 'w').write(''.join(' fcb %d\n' % v for v in sg6_page()))
        if TV:
            P = tv_picture(); R = []
            for r in P[0]:
                if R and R[-1][1] == r: R[-1][0] += 1
                else: R.append([1, r])
            f = lambda b: ' fcb ' + ','.join(map(str, b)) + '\n'
            open(out + '/gtvpic.asm', 'w').write('runs equ *\n' + ''.join(' fcb %d\n' % n + f(r) for n, r in R) + ' fcb 0\n ifeq SC-61\nlabels equ *\n' + ''.join(f(r) for p in P[1:] for r in p) + ' endc\n')
        if SAMPLES: open(out + '/sine64.bin', 'wb').write(bytes(round(127 + 127 * math.sin(i * math.pi / 32)) for i in range(64)))
        if TEXT2: text2_pages(out)
        for i, sc in SCREENS.items():
            if TEXT2: open(out + '/t2page1.bin', 'wb').write(open(out + ('/t2a.bin' if sc == 91 else '/t2b.bin'), 'rb').read()[:8000])
            tables(out, i, sc); a = B + {8: '/genh8.asm', 13: '/genh13.asm', 32: '/gtext.asm', 33: '/gtext.asm', 34: '/gtext.asm', 35: '/gtext.asm', 36: '/gtext.asm', 37: '/gtext.asm', 91: '/gtext2.asm', 92: '/gtext2.asm', 61: '/gtv.asm', 62: '/gtv.asm', 64: '/gtv.asm'}.get(sc, '/genh.asm')
            if sc in (10, 25, 60, 73): a = out + '/genh10.asm'; open(a, 'w').write(stress(open(B + '/gturbo.asm').read(), 320 if sc == 10 else 704 if sc == 60 else 352 if sc == 73 else 640))
            subprocess.run(['lwasm', '--format=decb', '-I', B, '-I', out, '-DSC=%d' % sc, *(['-DPTR=1'] if POINTER else ['-DSMP=1'] + (['-DTONE=1'] if sc == 25 else []) if SAMPLES else []), '-o', out + '/GENH%d.BIN' % i, a], check=True)
    else:
        n = 'GSOUND' if SOUND else 'GTURBO'
        subprocess.run(['lwasm', '--format=decb', '-I', out, '-o', out + '/' + n + '.BIN', B + '/' + ('gmatch' if os.environ.get('SET') == 'match' else n.lower()) + '.asm'], check=True)
    s = open(B + '/t5rom.asm').read() + ''.join(' fdb p%d\n' % PROGRAMS.index(n) for n in PROGRAMS)
    s += ''.join('p%d includebin "%s/%s.BIN"\n' % (i, out if ENH or n in ('GSOUND', 'GTURBO', 'MODPLAY') else G + '/test/gtiming', n) for i, n in enumerate(PROGRAMS) if PROGRAMS.index(n) == i)
    open(out + '/t5rom.asm', 'w').write(s + (' fill $ff,$9ff0-*\n' if MOD else ' fill $ff,$fff0-*\n') + ' fdb start,$feee,$fef1,$fef4,$fef7,$fefa,$fefd,start\n')
    subprocess.run(['lwasm', '--raw', '-o', out + '/t5rom.bin', out + '/t5rom.asm'], check=True)
    b = open(out + '/t5rom.bin', 'rb').read(); assert MOD and len(b) == 8192 or len(b) == 32768 and b[0x7fe0] == 0xff
    open(out + '/t5rom.hex', 'w').write('\n'.join('%02x' % x for x in b) + '\n')
    s = open(os.environ.get('MC6809', '/home/claude/src/mc6809') + '/mc6809i.v').read()
    s = re.sub(r'input\s+E,\s*input\s+Q,', 'input clk, input ce_e, input ce_q,', s, count=1); assert 'ce_e' in s
    s = sub(s, 'always @(negedge E)', 'always @(posedge clk) if (ce_e)'); s = sub(s, 'always @(negedge Q)', 'always @(posedge clk) if (ce_q)')
    s, n = re.subn(r'always @\(negedge NMISample2 or posedge wNMIClear\)\s*begin.*?\nend\n', 'always @(posedge clk) NMILatched <= 1;   // /NMI is not used here\n', s, flags=re.S); assert n == 1
    # the tool folded the clock enable into the flags' logic, the slowest path of the sound build; kept apart it goes straight to the flip-flops
    s = sub(s, 'cc <= cc_nxt;', 'cc <= cc_k;'); s = sub(s, 'always @(posedge clk) if (ce_e)', 'wire [7:0] cc_k /* synthesis syn_keep=1 */ = cc_nxt;\nalways @(posedge clk) if (ce_e)')
    open(out + '/mc6809i.v', 'w').write(s)
    fl = subprocess.run(['sh', '-c', open(G + '/sim/files.sh').read() + '\necho $FILES'], capture_output=True, text=True, env=dict(os.environ, COCOTANG=C + '/src')).stdout.split(); f = []
    for x in fl:
        n = os.path.basename(x)
        if n in ('coco3.v', 'gime_tang_top.v', 'coco3_hdmi.sv'):
            if n == 'coco3_hdmi.sv': x = 'rtl/coco3_dvi.sv'; n = 'coco3_dvi.sv'; f += [G + '/rtl/hdmi_encoder.v', G + '/rtl/hdmi_packets.v']
            s = open(G + '/' + x).read()
            if n == 'gime_tang_top.v':
                s = sub(s, 'inout [7:0] cpu_data,', 'input [7:0] cpu_data, output [7:0] cpu_data_o, output clk_o, output [15:0] late_o, output turbo_o,'); s = sub(s, '.beam_rd_addr(beam_rd_addr)', '.late_o(late_o),.beam_rd_addr(beam_rd_addr)')
                s, k = re.subn(r'    genvar cpu_data_bit;.*?end endgenerate\n', '    assign cpu_data_in=cpu_data; assign cpu_data_o=cpu_pin_data; assign clk_o=clk108; assign turbo_o=turbo_active;\n', s, flags=re.S); assert k == 1
            if n == 'gime_tang_top.v' and MENU: s = sub(s, 'output turbo_o,', "output turbo_o, input menu_on, input [1:0] menu_page,"); s = sub(s, "    wire menu_on=1'b0; wire [1:0] menu_page=2'd0;", '   ')
            if n == 'gime_tang_top.v' and TV: s = sub(s, 'output turbo_o,', 'output turbo_o, input [1:0] scanlines,'); s = sub(s, '    wire [1:0] scanlines=SCANLINES;\n', '')
            if n == 'coco3.v': s = sub(s, '.out_css(b_css),.late()', '.out_css(b_css),.late(late_o)'); s, k = re.subn(r'(input \[11:0\] beam_rd_addr)', r'output [15:0] late_o, \1', s); assert k == 1, k
            open(out + '/' + n, 'w').write(s); f.append(out + '/' + n)
        else: f.append(x if x[0] == '/' else G + '/' + x)
    s = sub(open(B + '/t5_top.v').read(), 'PROGRAMS = 11', 'PROGRAMS = %d' % len(PROGRAMS))
    if (ENH or MOD) and not TEXT:       # the memory window answers at $FFE1-$FFE7 too while the enhanced modes are on (since 2026-12-31): here the test's own counters go first. SET=text tests the window itself
        s = sub(s, "nsel <= A[14:3] == 12'hffc;", "nsel <= A[15:3] == 13'h1ffc;"); s = sub(s, 'nsel && sd == 0 && RW', 'nsel && RW', 2); s = sub(s, '!RW ? WD : !doe_n ? fd :', '!RW ? WD : nsel ? stat : !doe_n ? fd :')
    if MOD:                    # 8K of ROM; $FFE1: the song's next byte, $FFE2: not 0 when there is one
        s = sub(s, 'rom[0:32767]', 'rom[0:8191]'); s = sub(s, 'rom[A[14:0]]', 'rom[A[12:0]]')
        s = sub(s, "3'd1: stat <= lates[15:8]; 3'd2, 3'd6: stat <= lo;", "3'd1: stat <= song_d; 3'd2: stat <= {8{song_v}}; 3'd6: stat <= lo;")
        flash = os.environ.get('FLASH') == '1'; t = '    // ---- the song (t5_prep.py, SET=mod)\n    wire song_next = fall && nsel && RW && A[2:0] == 1; wire [7:0] song_d; wire song_v;\n'
        if flash:
            s = sub(s, '    input clkin, input s1,', '    output mspi_sclk, output mspi_cs, output mspi_mosi, input mspi_miso,\n    input clkin, input s1,')
            t += "    reg [1:0] go = 0; always @(posedge clk) go <= !nres ? 2'd0 : go == 2'd3 ? go : go + 2'd1;\n    spi_flash_reader #(.CLK_DIV(8)) flash(.clk(clk), .reset_n(1'b1), .start(go == 2'd1), .stop(!nres), .start_addr(24'h200000), .byte_ready(song_next), .byte_data(song_d), .byte_valid(song_v), .busy(), .mspi_cs(mspi_cs), .mspi_sclk(mspi_sclk), .mspi_miso(mspi_miso), .mspi_mosi(mspi_mosi));\n"
            if not any('spi_flash_reader' in x for x in f): f.append(C + '/src/memory/spi_flash_reader.v')
            open(out + '/extra.cst', 'w').write(''.join('IO_LOC "mspi_%s" %d;\nIO_PORT "mspi_%s" IO_TYPE=LVCMOS33 PULL_MODE=UP%s BANK_VCCIO=3.3;\n' % (n, p, n, '' if n == 'miso' else ' DRIVE=8') for n, p in (('sclk', 59), ('cs', 60), ('mosi', 61), ('miso', 62))))
        else:
            t += '    reg [7:0] song[0:%d]; initial $readmemh("song.hex", song); reg [15:0] song_at = 0; reg [7:0] song_q = 0, song_r = 0; assign song_d = song_r, song_v = 1\'b1;\n' % (songlen - 1)
            t += "    always @(posedge clk) begin song_q <= song[song_at]; song_r <= song_q; if (!nres) song_at <= 0; else if (song_next) song_at <= song_at + 16'd1; end\n"
        s = sub(s, '    // ---- the core as in the socket', t + '\n    // ---- the core as in the socket')
    if MENU:
        s = sub(s, 'wire krow0 = key &&', "wire krow0 = 1'b0 &&")
        s = sub(s, '    assign led_n =', "    reg [2:0] menu = 0; wire [2:0] menu_p = menu - 3'd2; reg keyd = 0; always @(posedge clk) begin keyd <= key; if (key && !keyd) menu <= menu == 4 ? 3'd0 : menu + 3'd1; end   // 0 no box, 1 the message, 2-4 the pages\n    assign led_n =")
        s = sub(s, NOCARTS, NOCARTS + ', .ENABLE_MENU(1)'); s = sub(s, '.turbo_o(turbo),', '.turbo_o(turbo), .menu_on(menu != 0), .menu_page(menu_p[1:0]),')
    if TV:                     # S1: a key on screen 1, the scanlines' strength on the others; back to none with each new screen
        s = sub(s, 'wire krow0 = key &&', 'wire krow0 = key && prog == 0 &&')
        s = sub(s, "    assign led_n = ~({2'd0, prog} + 6'd1);", "    reg [1:0] scan = 0; reg keyd = 0; always @(posedge clk) begin keyd <= key; if (!rst[RST_BITS]) scan <= 0; else if (key && !keyd && prog != 0) scan <= scan + 2'd1; end\n    wire [3:0] shown = prog + 4'd1; assign led_n = ~{scan, shown};")
        s = sub(s, '.turbo_o(turbo),', '.turbo_o(turbo), .scanlines(scan),')
    if SOUND: s = sub(s, NOCARTS, NOCARTS.replace('(0)', '(1)'))
    open(out + '/t5_top.v', 'w').write(s); f += [out + '/mc6809i.v', out + '/t5_top.v']
    open(out + '/files.txt', 'w').write('\n'.join(f) + '\n'); return f

if __name__ == '__main__': prep(sys.argv[1]); print(len(PROGRAMS), 'programs:', ' '.join('%d %s' % (i + 1, n) for i, n in enumerate(PROGRAMS)))
