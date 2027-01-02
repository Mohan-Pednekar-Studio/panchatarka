# Puzzle difficulty support

PanchaTarka uses the shared PuzzleCore common reasoning scale, not puzzle size or speed. Each family offers its own qualified common bands; higher common bands are not artificially offered.

| Puzzle family | Regional label | iOS Beginner | iOS Easy | iOS Medium | iOS Hard | iOS Expert | Android internal practice bands |
|---|---|:---:|:---:|:---:|:---:|:---:|---|
| Bhadra Ganita (Magic Square) | भद्रगणित | ✓ | ✓ | ✓ | ✓ | ✓ | Beginner, Easy, Medium, Hard, Expert |
| Sarvatobhadra (Pandiagonal Magic Square) | सर्वतोभद्र | ✓ | ✓ | ✓ | ✓ | — | Beginner, Easy, Medium, Hard |
| Aadu Puli Attam (Goat & Tiger) | ஆடு புலி ஆட்டம் | ✓ | ✓ | ✓ | — | — | Beginner, Easy, Medium |
| Pulli Kolam-inspired single-loop | புள்ளிக் கோலம் | ✓ | ✓ | — | — | — | Beginner, Easy |
| Turagapada (Knight’s Tour) | तुरगपद | ✓ | ✓ | ✓ | ✓ | — | Beginner, Easy, Medium, Hard |
| Pallanguzhi-inspired relay sowing | பல்லாங்குழி | ✓ | ✓ | ✓ | — | — | Beginner, Easy, Medium |
| Navakankari placement tactics | ಸಾಲು ಮನೆ ಆಟ | ✓ | ✓ | ✓ | — | — | Beginner, Easy, Medium |
| Meru Prastara-inspired number pyramid (internal) | मेरु प्रस्तार | ✓ | ✓ | — | — | — | Beginner, Easy |
| Pretwa capture tactics (internal) | बिहार | ✓ | ✓ | ✓ | — | — | Beginner, Easy, Medium |
| Dash Guti capture tactics (internal) | वाराणसी | ✓ | ✓ | ✓ | — | — | Beginner, Easy, Medium |
| Terhüchü capture tactics (internal) | Nagaland | ✓ | ✓ | ✓ | — | — | Beginner, Easy, Medium |
| Bagh Bandi tiger trap (internal) | Bengal | ✓ | ✓ | — | — | — | Beginner, Easy |
| Vai Lung Thlan seed capture (internal) | Mizoram | ✓ | ✓ | ✓ | — | — | Beginner, Easy, Medium |
| Chakravyuha ring maze (internal) | Haryana | ✓ | — | — | — | — | Beginner |

Medium for Goat & Tiger, relay sowing and mill placement is a forced win in three turns with one winning opening. Magic Square Medium to Expert are 4×4 boards; a seed without a proof moves to the next derived seed. Sarvatobhadra Medium and Hard are three or four clue boards graded by the common ladder. Today offers Beginner, Easy and Medium.

The two magic-square types generate unique solutions. Aadu Puli Attam generates a unique winning opening, with one immediate capture or one necessary prerequisite move against every legal defender reply; 32 seeds per supported band passed the shared proof. Bhadra Ganita uses ordinary rows, columns and diagonals, while Sarvatobhadra uses a four-by-four square with all eight cyclic diagonals. The latter's first two bands are individually checked by the shared logical-difficulty proof; a 64-seed sample in each band passed. Pulli Kolam-inspired practice qualifies local degree deductions and necessary combined connectivity deductions with 32 procedural anchors per band. Turagapada’s first four bands each passed 3/3 exact generated/replayed anchors (seeds 1, 42, 314); Expert passed 2/3, with generation/replay taking around 27–33 seconds on the accepted seeds. Expert is not offered in this on-demand practice build; prewarming and reliability require separate validation. Pallanguzhi-inspired tactics passed 64 distinct reachable positions per band, with unique direct capture or one necessary prerequisite opening against all legal replies, not raw seed drops. Navakankari placement tactics passed 64 distinct reachable boards per band, classified by direct or necessary setup placement under every legal opponent response including captures. These are engineering proof categories, not empirical ratings.

The number pyramid always gives five stones with exactly one solution (a full-rank check). Beginner finishes by completing one-gap sums; Easy stalls there and needs one unknown carried through the sums. 40 seeds per band are checked in the shared engine.

Maintain this table alongside any consumer catalogue or engine revision update. Do not label a repeated or lengthy mechanical task harder purely because it takes additional time. Shared internal practice only; Android bands show source-backed internal selectable routes, not physical-device validation, daily or competitive access. The isolated internal browser and the additional Apple platform source pilots use the same 14/41 catalogue; the released public profile stays 7/24. A dash in Android means no admitted route. Regional labels sometimes identify the documented place rather than a native-script game name.

Pretwa, Dash Guti and Terhüchü (internal builds only): Beginner, Easy and Medium are a forced win in one, two or three turns with one winning first turn, proved by searching every reply on generation. Hard and Expert are not offered.

Bagh Bandi and Vai Lung Thlan have one first move that wins in the turns of the band, proved on generation. The Chakravyuha maze is a spanning tree, so it has one way in; it is offered at one level because a bigger maze is only longer.

### Android full common internal catalogue

The existing Android renderers acquire the eight missing qualified bands
from the same product selection as iOS: Bhadra Ganita medium/hard/expert,
Sarvatobhadra medium/hard, Aadu Puli Attam medium, Pallanguzhi medium and
Navakankari medium. This gives all 14 current families / 41 qualified bands
from the pinned reviewed shared engine. All preview selectors derive their band order from the generated product catalogue, which the Swift test checks against actual neutral capabilities. Older Sarvatobhadra and
Hunt/Loop input records preserve their recipe identifiers and byte formats;
earlier bands use exactly the old V1 path, newly admitted bands the additive
V2 path. Real host JNI proves old V1 fixture bytes, new square/hunt replay,
all 17 additional route/record and CAS checks, and true three-turn tactical
sessions. Actual Android device/UI verification remains separate.

### Full qualified native practice pilots

Mac, Apple TV, Vision and Watch now share one catalogue-based local practice
host for **14 families / 41 product-supported bands**, including the seven
internal-preview families. The released-family bands come from the existing
product manifest (Turagapada Expert remains deliberately prewarm-only); the
internal preview bands intersect the linked neutral capability descriptor.
The generated preview bands are checked against that same engine intersection in CI. Every route uses the existing shared practice engine (V1 or V2) for accepted
seed, actual input replay, legal moves, validation and completion. The host
renders numbers, pyramids, links, capture graphs, seed pits, mill placement
and ring-maze paths with native visible buttons; full practice has a separate
save key and the previous square/wrist practice remains reachable. It neither
advances phone progress nor enters daily, friend, paid or public release flows.

All 41 family/band pairs have host witnesses for actual generation/accepted
seed, edits or legal actions, exact input-only record roundtrip/replay and
Undo where applicable. This is source and host evidence, not signed platform
or physical remote/Crown/viewport proof. Native SDK compilation, distribution
and real device interaction must still be verified.
