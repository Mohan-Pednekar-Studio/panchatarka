package com.mohanpednekar.panchatarka;

/** Worker-thread-only local Bhadra Ganita coordinator. UI receives immutable
 * committed snapshots, never pending candidates or Activity/Bundle state. */
final class MagicPracticeCoordinator {
    enum Status { NEEDS_RELOAD, MISSING, MALFORMED, PLAYABLE }
    static final class ViewState {
        final Status status;
        final ExtraPracticeSession session;
        private ViewState(Status status,ExtraPracticeSession session) { this.status=status;this.session=session; }
        boolean canStart() { return status!=Status.NEEDS_RELOAD; }
        boolean needsReplacementConfirmation() { return status==Status.MALFORMED||status==Status.PLAYABLE; }
        boolean canEdit(int index) {
            return status==Status.PLAYABLE&&session.board.playing()&&index>=0&&index<session.entries().length
                &&session.board.givens()[index]==null;
        }
    }
    private final ExtraPracticeWire wire;
    private final ExtraPracticeStore store;
    private ExtraPracticeStore.Observation committed;
    MagicPracticeCoordinator(ExtraPracticeWire wire,ExtraPracticeStore store) {
        if(wire==null||store==null) throw new IllegalArgumentException("Missing magic practice boundary");
        this.wire=wire;this.store=store;
    }
    ViewState snapshot() {
        if(committed==null) return new ViewState(Status.NEEDS_RELOAD,null);
        switch(committed.status) {
            case MISSING: return new ViewState(Status.MISSING,null);
            case MALFORMED: return new ViewState(Status.MALFORMED,null);
            case RESTORED: return new ViewState(Status.PLAYABLE,committed.session);
            default: throw new IllegalStateException("Unknown observation");
        }
    }
    ViewState reload() throws Exception {
        committed=null;adopt(store.load());return snapshot();
    }
    ViewState startNew(String band,String rootSeed,boolean replacementConfirmed) throws Exception {
        ViewState before=snapshot();
        if(!before.canStart()) throw new IllegalStateException("Reload saved practice first");
        if(before.needsReplacementConfirmation()&&!replacementConfirmed)
            throw new IllegalArgumentException("Explicit replacement confirmation required");
        ExtraPracticeSession initial=ExtraPracticeSession.generate(wire,ExtraPracticeWire.Family.MAGIC,band,rootSeed);
        requireMagic(initial);
        ExtraPracticeStore.Observation expected=committed;
        // An attempted commit consumes its observation, even on failure.
        committed=null;
        adopt(expected.status==ExtraPracticeStore.Status.MALFORMED
            ? store.replaceMalformed(expected,initial) : store.startNew(expected,initial));
        return snapshot();
    }
    ViewState edit(int index,Integer value) throws Exception {
        ViewState before=snapshot();
        if(!before.canEdit(index)) throw new IllegalArgumentException("Cell is not editable");
        ExtraPracticeSession current=before.session;
        if(value!=null&&!ExtraPracticeBoard.contains(current.board.symbols(),value))
            throw new IllegalArgumentException("Not a symbol for this board");
        if(java.util.Objects.equals(current.entries()[index],value)) return before;
        ExtraPracticeSession candidate=current.edit(index,value);
        requireMagic(candidate);
        ExtraPracticeStore.Observation expected=committed;committed=null;
        adopt(store.commitProgress(expected,candidate));return snapshot();
    }
    private void adopt(ExtraPracticeStore.Observation verified) {
        if(verified.status==ExtraPracticeStore.Status.RESTORED) requireMagic(verified.session);
        committed=verified;
    }
    private static void requireMagic(ExtraPracticeSession session) {
        if(session==null||session.board.family!=ExtraPracticeWire.Family.MAGIC)
            throw new IllegalStateException("Wrong Bhadra Ganita family");
        // Calibrated Easy may use a larger legacy geometry; never infer size
        // from band. These are the pinned Magic family supported geometries.
        int size=session.board.size,count=size*size;
        if(size<3||size>5||session.board.symbols().length!=count||
            session.entries().length!=count||session.board.givens().length!=count)
            throw new IllegalStateException("Unsupported Bhadra Ganita geometry");
    }
}
