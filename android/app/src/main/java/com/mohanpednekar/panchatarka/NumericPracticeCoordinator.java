package com.mohanpednekar.panchatarka;

import java.util.ArrayDeque;
import java.util.Arrays;
import java.util.Deque;
import java.util.Objects;

/** Worker-thread-only common boundary for schema-2 numeric family practice.
 * UI receives immutable committed snapshots, never pending candidates.
 * Mechanics, validation and outcome always come from the pinned engine.
 */
abstract class NumericPracticeCoordinator {
    enum Status { NEEDS_RELOAD, MISSING, MALFORMED, PLAYABLE }
    static final class Edit {
        final int index; final Integer before,after;
        Edit(int index,Integer before,Integer after) { this.index=index;this.before=before;this.after=after; }
    }
    /** Session-local bounded history, independently testable without replaying
     * hundreds of real engine requests. Only committed edits enter this deque. */
    static final class History {
        private static final int LIMIT=128;
        private final Deque<Edit> edits=new ArrayDeque<>();
        void remember(Edit edit) {
            edits.addLast(edit);
            if(edits.size()>LIMIT) edits.removeFirst();
        }
        boolean isEmpty() { return edits.isEmpty(); }
        Edit peekLast() { return edits.peekLast(); }
        void removeLast() { edits.removeLast(); }
        void clear() { edits.clear(); }
    }
    static final class ViewState {
        final Status status;
        final ExtraPracticeSession session;
        private final boolean undoAvailable;
        private ViewState(Status status,ExtraPracticeSession session,boolean undoAvailable) {
            this.status=status;this.session=session;this.undoAvailable=undoAvailable;
        }
        boolean canStart() { return status!=Status.NEEDS_RELOAD; }
        boolean needsReplacementConfirmation() { return status==Status.MALFORMED||status==Status.PLAYABLE; }
        boolean canEdit(int index) {
            return status==Status.PLAYABLE&&session.board.playing()&&index>=0&&index<session.entries().length
                &&session.board.givens()[index]==null;
        }
        boolean canUndo() { return undoAvailable&&status==Status.PLAYABLE&&session.board.playing(); }
        int filled() {
            if(session==null) return 0;
            int filled=0;for(Integer entry:session.entries()) if(entry!=null) filled++;
            return filled;
        }
        int[] unused() {
            if(session==null) return new int[0];
            Integer[] entries=session.entries();
            int[] symbols=session.board.symbols(),unused=new int[symbols.length];int count=0;
            for(int symbol:symbols) {
                boolean used=false;for(Integer entry:entries) if(entry!=null&&entry==symbol) used=true;
                if(!used) unused[count++]=symbol;
            }
            return Arrays.copyOf(unused,count);
        }
    }
    private final ExtraPracticeWire.Family family;
    private final ExtraPracticeWire wire;
    private final ExtraPracticeStore store;
    private final History history=new History();
    private ExtraPracticeStore.Observation committed;
    NumericPracticeCoordinator(ExtraPracticeWire.Family family,ExtraPracticeWire wire,ExtraPracticeStore store) {
        if(family==null||!family.numeric||wire==null||store==null||!store.ownsFamily(family))
            throw new IllegalArgumentException("Missing or mismatched numeric practice boundary");
        this.family=family;this.wire=wire;this.store=store;
    }
    ViewState snapshot() {
        if(committed==null) return new ViewState(Status.NEEDS_RELOAD,null,false);
        switch(committed.status) {
            case MISSING: return new ViewState(Status.MISSING,null,false);
            case MALFORMED: return new ViewState(Status.MALFORMED,null,false);
            case RESTORED: return new ViewState(Status.PLAYABLE,committed.session,!history.isEmpty());
            default: throw new IllegalStateException("Unknown observation");
        }
    }
    ViewState reload() throws Exception {
        committed=null;history.clear();adopt(store.load());return snapshot();
    }
    ViewState startNew(String band,String rootSeed,boolean replacementConfirmed) throws Exception {
        ViewState before=snapshot();
        if(!before.canStart()) throw new IllegalStateException("Reload saved practice first");
        if(before.needsReplacementConfirmation()&&!replacementConfirmed)
            throw new IllegalArgumentException("Explicit replacement confirmation required");
        // Generating a candidate cannot write progress or consume history.
        ExtraPracticeSession initial=ExtraPracticeSession.generate(wire,family,band,rootSeed);requireBoard(initial);
        ExtraPracticeStore.Observation expected=committed;
        committed=null;history.clear();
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
        Integer previous=current.entries()[index];
        if(Objects.equals(previous,value)) return before;
        commit(current.edit(index,value));
        // Add history only after actual authoritative durable commit.
        history.remember(new Edit(index,previous,value));
        return snapshot();
    }
    ViewState undo() throws Exception {
        ViewState before=snapshot();
        if(!before.canUndo()) throw new IllegalArgumentException("No editable committed history");
        Edit last=history.peekLast();
        if(!before.canEdit(last.index)||!Objects.equals(before.session.entries()[last.index],last.after))
            throw new IllegalStateException("Undo history differs from committed input");
        commit(before.session.edit(last.index,last.before));
        history.removeLast();return snapshot();
    }
    private void commit(ExtraPracticeSession candidate) throws Exception {
        requireBoard(candidate);
        ExtraPracticeStore.Observation expected=committed;committed=null;
        try { adopt(store.commitProgress(expected,candidate)); }
        catch(Exception|LinkageError uncertain) { history.clear();throw uncertain; }
    }
    private void adopt(ExtraPracticeStore.Observation verified) {
        if(verified.status==ExtraPracticeStore.Status.RESTORED) requireBoard(verified.session);
        committed=verified;
    }
    private void requireBoard(ExtraPracticeSession session) {
        if(session==null||session.board.family!=family)
            throw new IllegalStateException("Wrong numeric practice family");
        // Calibrated bands may use differing legacy geometries; use measured
        // actual geometry, never infer board from difficulty.
        int size=session.board.size,count=family==ExtraPracticeWire.Family.PYRAMID?size*(size+1)/2:size*size;
        int symbolCount=family==ExtraPracticeWire.Family.PYRAMID?144:count;
        if(!supportsSize(size)||session.board.symbols().length!=symbolCount||
            session.entries().length!=count||session.board.givens().length!=count)
            throw new IllegalStateException("Unsupported numeric practice geometry");
    }
    protected abstract boolean supportsSize(int size);
}
