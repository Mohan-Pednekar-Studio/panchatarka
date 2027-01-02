package com.mohanpednekar.panchatarka;

/** Worker-thread boundary for the typed V2 capture hop histories.
 * Only replay-verified durable observations become visible; the engine owns all rules.
 */
final class LeapPracticeCoordinator {
    enum Status { NEEDS_RELOAD, MISSING, MALFORMED, PLAYABLE }
    static final class ViewState {
        final Status status;
        final ExtraPracticeSession session;
        private ViewState(Status status,ExtraPracticeSession session) { this.status=status;this.session=session; }
        boolean canStart() { return status!=Status.NEEDS_RELOAD; }
        boolean needsReplacementConfirmation() { return status==Status.MALFORMED||status==Status.PLAYABLE; }
        boolean canPlay(int from,int to) {
            return status==Status.PLAYABLE&&session.board.playing()&&from>=0&&from<25&&to>=0&&to<25&&from!=to&&session.board.leap.allows(new ExtraPracticeWire.Move(from,to));
        }
        // The existing native practice permits a failed attempt to be undone,
        // but won puzzles stay terminal. Only saved player inputs are replayed.
        boolean canUndo() { return status==Status.PLAYABLE&&!session.board.solved()&&session.moves().length>0; }
    }

    private final ExtraPracticeWire.Family family;
    private final ExtraPracticeWire wire;
    private final ExtraPracticeStore store;
    private ExtraPracticeStore.Observation committed;

    LeapPracticeCoordinator(ExtraPracticeWire.Family family,ExtraPracticeWire wire,ExtraPracticeStore store) {
        if((family==null||!family.typedMoves())||
            wire==null||store==null||!store.ownsFamily(family))
            throw new IllegalArgumentException("Missing or mismatched tactical practice boundary");
        this.family=family;this.wire=wire;this.store=store;
    }
    ViewState snapshot() {
        if(committed==null) return new ViewState(Status.NEEDS_RELOAD,null);
        switch(committed.status) {
            case MISSING: return new ViewState(Status.MISSING,null);
            case MALFORMED: return new ViewState(Status.MALFORMED,null);
            case RESTORED: return new ViewState(Status.PLAYABLE,committed.session);
            default: throw new IllegalStateException("Unknown tactical observation");
        }
    }
    ViewState reload() throws Exception {
        committed=null;adopt(store.load());return snapshot();
    }
    ViewState startNew(String band,String seed,boolean confirmed) throws Exception {
        ViewState before=snapshot();
        if(!before.canStart()) throw new IllegalStateException("Reload saved practice first");
        if(before.needsReplacementConfirmation()&&!confirmed)
            throw new IllegalArgumentException("Explicit replacement confirmation required");
        ExtraPracticeSession initial=ExtraPracticeSession.generate(wire,family,band,seed);requireFamily(initial);
        ExtraPracticeStore.Observation expected=committed;committed=null;
        adopt(expected.status==ExtraPracticeStore.Status.MALFORMED
            ?store.replaceMalformed(expected,initial):store.startNew(expected,initial));
        return snapshot();
    }
    ViewState hop(int from,int to) throws Exception {
        ViewState before=snapshot();
        if(!before.canPlay(from,to)) throw new IllegalArgumentException("Unavailable tactical input");
        commit(before.session.hop(from,to));return snapshot();
    }
    ViewState restart(boolean confirmed) throws Exception {
        ViewState before=snapshot();
        if(!confirmed||!RegionalPracticeRules.supports(family)||before.status!=Status.PLAYABLE)
            throw new IllegalArgumentException("Confirmed regional restart requires a saved board");
        commit(before.session.restartRegional());return snapshot();
    }
    ViewState undo() throws Exception {
        ViewState before=snapshot();
        if(!before.canUndo()) throw new IllegalArgumentException("No undoable committed input");
        commit(before.session.undoLeap());return snapshot();
    }
    private void commit(ExtraPracticeSession candidate) throws Exception {
        requireFamily(candidate);
        ExtraPracticeStore.Observation expected=committed;committed=null;
        adopt(store.commitProgress(expected,candidate));
    }
    private void adopt(ExtraPracticeStore.Observation observed) {
        if(observed.status==ExtraPracticeStore.Status.RESTORED) requireFamily(observed.session);
        committed=observed;
    }
    private void requireFamily(ExtraPracticeSession session) {
        if(session==null||session.board.family!=family||session.entries().length!=0||session.inputs().length!=0||session.board.leap==null)
            throw new IllegalStateException("Unexpected tactical practice family");
    }
}
