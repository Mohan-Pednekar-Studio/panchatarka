# Puzzle difficulty support

PanchaTarka uses the shared PuzzleCore common reasoning scale, not puzzle size or speed. Each family offers its own qualified common bands; higher common bands are not artificially offered.

| Puzzle family | Native name | Beginner | Easy | Medium | Hard | Expert |
|---|---|:---:|:---:|:---:|:---:|:---:|
| Bhadra Ganita (Magic Square) | ✓ | ✓ | ✓ | ✓ | ✓ |
| Sarvatobhadra (Pandiagonal Magic Square) | ✓ | ✓ | ✓ | ✓ | — |
| Aadu Puli Attam (Goat & Tiger) | ✓ | ✓ | ✓ | — | — |
| Pulli Kolam-inspired single-loop | புள்ளிக் கோலம் | ✓ | ✓ | — | — | — |
| Turagapada (Knight’s Tour) | तुरगपद | ✓ | ✓ | ✓ | ✓ | — |
| Pallanguzhi-inspired relay sowing | ✓ | ✓ | ✓ | — | — |
| Navakankari placement tactics | ✓ | ✓ | ✓ | — | — |
| Meru Prastara-inspired number pyramid (internal builds only) | ✓ | ✓ | — | — | — |
| Pretwa capture tactics (internal builds only) | ✓ | ✓ | ✓ | — | — |
| Dash Guti capture tactics (internal builds only) | ✓ | ✓ | ✓ | — | — |
| Terhüchü capture tactics (internal builds only) | ✓ | ✓ | ✓ | — | — |
| Bagh Bandi tiger trap (internal builds only) | ✓ | ✓ | — | — | — |
| Vai Lung Thlan seed capture (internal builds only) | ✓ | ✓ | ✓ | — | — |
| Chakravyuha ring maze (internal builds only) | ✓ | — | — | — | — |

Medium for Goat & Tiger, relay sowing and mill placement is a forced win in three turns with one winning opening. Magic Square Medium to Expert are 4×4 boards; a seed without a proof moves to the next derived seed. Sarvatobhadra Medium and Hard are three or four clue boards graded by the common ladder. Today offers Beginner, Easy and Medium.

The two magic-square types generate unique solutions. Aadu Puli Attam generates a unique winning opening, with one immediate capture or one necessary prerequisite move against every legal defender reply; 32 seeds per supported band passed the shared proof. Bhadra Ganita uses ordinary rows, columns and diagonals, while Sarvatobhadra uses a four-by-four square with all eight cyclic diagonals. The latter's first two bands are individually checked by the shared logical-difficulty proof; a 64-seed sample in each band passed. Pulli Kolam-inspired practice qualifies local degree deductions and necessary combined connectivity deductions with 32 procedural anchors per band. Turagapada’s first four bands each passed 3/3 exact generated/replayed anchors (seeds 1, 42, 314); Expert passed 2/3, with generation/replay taking around 27–33 seconds on the accepted seeds. Expert is not offered in this on-demand practice build; prewarming and reliability require separate validation. Pallanguzhi-inspired tactics passed 64 distinct reachable positions per band, with unique direct capture or one necessary prerequisite opening against all legal replies, not raw seed drops. Navakankari placement tactics passed 64 distinct reachable boards per band, classified by direct or necessary setup placement under every legal opponent response including captures. These are engineering proof categories, not empirical ratings.

The number pyramid always gives five stones with exactly one solution (a full-rank check). Beginner finishes by completing one-gap sums; Easy stalls there and needs one unknown carried through the sums. 40 seeds per band are checked in the shared engine.

Maintain this table alongside any consumer catalogue or engine revision update. Do not label a repeated or lengthy mechanical task harder purely because it takes additional time. Native practice only; neither daily or competitive access nor Android gameplay is implied.

Pretwa, Dash Guti and Terhüchü (internal builds only): Beginner, Easy and Medium are a forced win in one, two or three turns with one winning first turn, proved by searching every reply on generation. Hard and Expert are not offered.

Bagh Bandi and Vai Lung Thlan have one first move that wins in the turns of the band, proved on generation. The Chakravyuha maze is a spanning tree, so it has one way in; it is offered at one level because a bigger maze is only longer.
