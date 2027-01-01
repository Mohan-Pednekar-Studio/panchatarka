package com.mohanpednekar.panchatarka;

/** Public instructions for the three regional local-only practice additions.
 * The engine still owns every move and result; this carries no puzzle answer. */
final class RegionalPracticeRules {
    static boolean supports(ExtraPracticeWire.Family family){
        return family==ExtraPracticeWire.Family.TIGER_TRAP||family==ExtraPracticeWire.Family.SEED_CAPTURE||family==ExtraPracticeWire.Family.RING_MAZE;
    }
    static String seenKey(ExtraPracticeWire.Family family){
        if(!supports(family))throw new IllegalArgumentException("Unknown regional rules");
        return "regional-practice.rules-seen.v1."+family.wire;
    }
    static String instructions(ExtraPracticeWire.Family family){
        String text;
        if(family==ExtraPracticeWire.Family.TIGER_TRAP){
            text="Move one goat from a pile or single stone to an empty adjacent point along a drawn line. Select a goat, then a legal destination.\n\n"+
                "After your move, if the attempt continues, one tiger automatically replies: it can step into an empty adjacent point or leap over a goat or pile into an empty point, taking one goat. Trap both tigers before the displayed turn limit runs out.";
        }else if(family==ExtraPracticeWire.Family.SEED_CAPTURE){
            text="Choose a nonempty pit in your row. Lift its seeds and sow one at a time into subsequent pits. The direction is your pits 1 to 6, then opponent pits 1 to 6, then back to your pit 1. The opponent row is drawn in reverse so the direction goes around the board.\n\n"+
                "If the last seed lands alone, take it and each preceding pit containing exactly one seed until the run ends. If the attempt continues, the opponent automatically chooses a pit and replies using the same sowing and capture rules. Collect the displayed target before your turns run out.";
        }else if(family==ExtraPracticeWire.Family.RING_MAZE){
            text="Start at the outer entrance, ring 1, sector 1. Move along an open passage to an adjoining cell until you reach the centre. Select a legal neighbour on the board or in the move list. The optional map guide describes every open passage.\n\n"+
                "Return to the previous cell to retract one step along your trail; Undo also takes you back. Closed passages cannot be crossed.";
        }else throw new IllegalArgumentException("Unknown regional rules");
        return text+"\n\nUntimed local practice. Restart restores this same board and clears its moves. Choose a difficulty to request a new puzzle.";
    }
    private RegionalPracticeRules(){}
}
