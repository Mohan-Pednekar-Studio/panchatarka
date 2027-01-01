package com.mohanpednekar.panchatarka;

import java.util.Arrays;

/** Immutable candidate state. A future durable caller commits before adopting; no file or UI access here. */
final class ExtraPracticeSession {
    final ExtraPracticeBoard board;
    private final ExtraPracticeWire wire;
    private final ExtraPracticeBoard root;
    private final Integer[] entries;
    private final int[] inputs;
    private final ExtraPracticeWire.Move[] moves;
    private ExtraPracticeSession(ExtraPracticeWire wire, ExtraPracticeBoard root, ExtraPracticeBoard board,
                                 Integer[] entries, int[] inputs, ExtraPracticeWire.Move[] moves) {
        this.wire=wire; this.root=root; this.board=board; this.entries=entries.clone(); this.inputs=inputs.clone();this.moves=moves.clone();
    }
    Integer[] entries() { return entries.clone(); }
    int[] inputs() { return inputs.clone(); }
    ExtraPracticeWire.Move[] moves(){return moves.clone();}
    static ExtraPracticeSession generate(ExtraPracticeWire wire, ExtraPracticeWire.Family family, String band, String rootSeed) throws Exception {
        ExtraPracticeBoard initial=wire.generate(family,band,rootSeed);
        ExtraPracticeBoard replay=family.numeric?wire.numeric(family,band,initial.seed,initial.givens()):
            family.typedMoves()?wire.leap(family,band,initial.seed,new ExtraPracticeWire.Move[0]):wire.tactical(family,band,initial.seed,new int[0]);
        if(!initial.sameVisibleState(replay)) throw new IllegalStateException("Initial board does not replay");
        return new ExtraPracticeSession(wire,initial,replay,initial.givens(),new int[0],new ExtraPracticeWire.Move[0]);
    }
    static ExtraPracticeSession reopenNumeric(ExtraPracticeWire wire, ExtraPracticeWire.Family family,
                                              String band,String acceptedSeed,Integer[] entries) throws Exception {
        ExtraPracticeSession initial=generate(wire,family,band,acceptedSeed);
        if (!family.numeric||!initial.board.seed.equals(acceptedSeed)) throw new IllegalArgumentException("Saved seed changed");
        return initial.replaceEntries(entries);
    }
    static ExtraPracticeSession reopenTactical(ExtraPracticeWire wire, ExtraPracticeWire.Family family,
                                               String band,String acceptedSeed,int[] inputs) throws Exception {
        ExtraPracticeSession initial=generate(wire,family,band,acceptedSeed);
        if (family.numeric||family.typedMoves()||!initial.board.seed.equals(acceptedSeed)) throw new IllegalArgumentException("Saved seed changed");
        return initial.replaceInputs(inputs);
    }
    static ExtraPracticeSession reopenLeap(ExtraPracticeWire wire,ExtraPracticeWire.Family family,String band,
                                           String acceptedSeed,ExtraPracticeWire.Move[] moves) throws Exception {
        ExtraPracticeSession initial=generate(wire,family,band,acceptedSeed);
        if(!family.typedMoves()||!initial.board.seed.equals(acceptedSeed))throw new IllegalArgumentException("Saved leap seed changed");
        return initial.replaceMoves(moves);
    }
    ExtraPracticeSession restartRegional() throws Exception {
        if(!RegionalPracticeRules.supports(board.family))throw new IllegalArgumentException("Regional restart only");
        ExtraPracticeSession reset=board.family.typedMoves()?replaceMoves(new ExtraPracticeWire.Move[0]):replaceInputs(new int[0]);
        if(!root.sameVisibleState(reset.board))throw new IllegalStateException("Restart changed initial board");
        return reset;
    }
    ExtraPracticeSession hop(int from,int to) throws Exception {
        ExtraPracticeWire.Move move=new ExtraPracticeWire.Move(from,to);
        if(!board.family.typedMoves()||!board.playing()||!board.leap.allows(move)||moves.length>=board.family.historyLimit(board.band))throw new IllegalArgumentException("Unavailable leap");
        ExtraPracticeWire.Move[] next=Arrays.copyOf(moves,moves.length+1);next[moves.length]=move;return replaceMoves(next);
    }
    ExtraPracticeSession undoLeap() throws Exception {
        if(!board.family.typedMoves()||moves.length==0||board.solved())throw new IllegalArgumentException("No leap to undo");
        return replaceMoves(Arrays.copyOf(moves,moves.length-1));
    }
    private ExtraPracticeSession replaceMoves(ExtraPracticeWire.Move[] next) throws Exception {
        if(next==null||!board.family.typedMoves())throw new IllegalArgumentException("Missing leap history");
        next=next.clone();ExtraPracticeBoard accepted=wire.leap(board.family,board.band,board.seed,next);
        root.requireSamePuzzle(accepted);
        return new ExtraPracticeSession(wire,root,accepted,NO_ENTRIES,new int[0],next);
    }
    ExtraPracticeSession edit(int index,Integer value) throws Exception {
        if(!board.family.numeric||!board.playing()||index<0||index>=entries.length||root.givens()[index]!=null)
            throw new IllegalArgumentException("Locked or unavailable entry");
        Integer[] next=entries.clone(); next[index]=value; return replaceEntries(next);
    }
    ExtraPracticeSession play(int point) throws Exception {
        if(board.family.numeric||board.family.typedMoves()||!board.playing()||!ExtraPracticeBoard.contains(board.legal(),point))
            throw new IllegalArgumentException("Unavailable input");
        if(board.family==ExtraPracticeWire.Family.RING_MAZE){
            // The wire stores the canonical simple path, not a list of taps.
            // An actual step to the prior open neighbour removes the final cell.
            int[] path=board.player();
            if(path.length>1&&path[path.length-2]==point)return replaceInputs(Arrays.copyOf(inputs,inputs.length-1));
        }
        int[] next=Arrays.copyOf(inputs,inputs.length+1);next[inputs.length]=point;return replaceInputs(next);
    }
    ExtraPracticeSession undoTactical() throws Exception {
        if(board.family.numeric||board.family.typedMoves()||inputs.length==0) throw new IllegalArgumentException("No tactical input to undo");
        return replaceInputs(Arrays.copyOf(inputs,inputs.length-1));
    }
    private ExtraPracticeSession replaceEntries(Integer[] next) throws Exception {
        if(next==null||next.length!=root.givens().length) throw new IllegalArgumentException("Wrong saved entries count");
        next=next.clone();
        Integer[] givens=root.givens();
        for(int i=0;i<next.length;i++) if(givens[i]!=null&&!givens[i].equals(next[i]))
            throw new IllegalArgumentException("Saved input changed a given");
        ExtraPracticeBoard accepted=wire.numeric(board.family,board.band,board.seed,next);
        root.requireSamePuzzle(accepted);
        return new ExtraPracticeSession(wire,root,accepted,next,new int[0],new ExtraPracticeWire.Move[0]);
    }
    private ExtraPracticeSession replaceInputs(int[] next) throws Exception {
        if(next==null) throw new IllegalArgumentException("Missing tactical history");
        next=next.clone();
        ExtraPracticeBoard accepted=wire.tactical(board.family,board.band,board.seed,next);
        root.requireSamePuzzle(accepted);
        return new ExtraPracticeSession(wire,root,accepted,NO_ENTRIES,next,new ExtraPracticeWire.Move[0]);
    }
    private static final Integer[] NO_ENTRIES=new Integer[0];
}
