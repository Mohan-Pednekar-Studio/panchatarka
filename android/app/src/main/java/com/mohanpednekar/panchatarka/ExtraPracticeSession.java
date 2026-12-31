package com.mohanpednekar.panchatarka;

import java.util.Arrays;

/** Immutable candidate state. A future durable caller commits before adopting; no file or UI access here. */
final class ExtraPracticeSession {
    final ExtraPracticeBoard board;
    private final ExtraPracticeWire wire;
    private final ExtraPracticeBoard root;
    private final Integer[] entries;
    private final int[] inputs;
    private ExtraPracticeSession(ExtraPracticeWire wire, ExtraPracticeBoard root, ExtraPracticeBoard board,
                                 Integer[] entries, int[] inputs) {
        this.wire=wire; this.root=root; this.board=board; this.entries=entries.clone(); this.inputs=inputs.clone();
    }
    Integer[] entries() { return entries.clone(); }
    int[] inputs() { return inputs.clone(); }
    static ExtraPracticeSession generate(ExtraPracticeWire wire, ExtraPracticeWire.Family family, String band, String rootSeed) throws Exception {
        ExtraPracticeBoard initial=wire.generate(family,band,rootSeed);
        ExtraPracticeBoard replay=family.numeric?wire.numeric(family,band,initial.seed,initial.givens()):
            wire.tactical(family,band,initial.seed,new int[0]);
        if(!initial.sameVisibleState(replay)) throw new IllegalStateException("Initial board does not replay");
        return new ExtraPracticeSession(wire,initial,replay,initial.givens(),new int[0]);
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
        if (family.numeric||!initial.board.seed.equals(acceptedSeed)) throw new IllegalArgumentException("Saved seed changed");
        return initial.replaceInputs(inputs);
    }
    ExtraPracticeSession edit(int index,Integer value) throws Exception {
        if(!board.family.numeric||!board.playing()||index<0||index>=entries.length||root.givens()[index]!=null)
            throw new IllegalArgumentException("Locked or unavailable entry");
        Integer[] next=entries.clone(); next[index]=value; return replaceEntries(next);
    }
    ExtraPracticeSession play(int point) throws Exception {
        if(board.family.numeric||!board.playing()||!ExtraPracticeBoard.contains(board.legal(),point))
            throw new IllegalArgumentException("Unavailable input");
        int[] next=Arrays.copyOf(inputs,inputs.length+1);next[inputs.length]=point;return replaceInputs(next);
    }
    ExtraPracticeSession undoTactical() throws Exception {
        if(board.family.numeric||inputs.length==0) throw new IllegalArgumentException("No tactical input to undo");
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
        return new ExtraPracticeSession(wire,root,accepted,next,new int[0]);
    }
    private ExtraPracticeSession replaceInputs(int[] next) throws Exception {
        if(next==null) throw new IllegalArgumentException("Missing tactical history");
        next=next.clone();
        ExtraPracticeBoard accepted=wire.tactical(board.family,board.band,board.seed,next);
        root.requireSamePuzzle(accepted);
        return new ExtraPracticeSession(wire,root,accepted,NO_ENTRIES,next);
    }
    private static final Integer[] NO_ENTRIES=new Integer[0];
}
