package com.mohanpednekar.panchatarka;

import java.nio.file.Files;
import java.nio.file.Path;
import java.util.Arrays;
import java.util.HashSet;

/** Actual JNI + existing host atomic-rename backend. No Activity/device proof. */
public final class NativeKnightPracticeCoordinatorSmoke {
    static final ExtraPracticeWire.Family KNIGHT=ExtraPracticeWire.Family.KNIGHT;
    static final ExtraPracticeWire.Family MAGIC=ExtraPracticeWire.Family.MAGIC;
    static void check(boolean result,String reason) { if(!result) throw new AssertionError(reason); }
    static void same(NumericPracticeCoordinator.ViewState a,NumericPracticeCoordinator.ViewState b) {
        check(a.status==b.status,"Coordinator state differs");
        NativeExtraPracticeStoreSmoke.same(a.session,b.session);
    }
    static KnightPracticeCoordinator knight(ExtraPracticeWire wire,NativeExtraPracticeStoreSmoke.HostBackend backend) {
        return new KnightPracticeCoordinator(wire,new ExtraPracticeStore(KNIGHT,wire,backend));
    }
    static void checkPalette(NumericPracticeCoordinator.ViewState view) {
        HashSet<Integer> used=new HashSet<>();int filled=0;
        for(Integer n:view.session.entries()) if(n!=null) { used.add(n);filled++; }
        check(view.filled()==filled,"Wrong filled count");
        int[] unused=view.unused();
        check(unused.length==view.session.board.symbols().length-used.size(),"Wrong remaining palette count");
        for(int n:unused) check(!used.contains(n),"Used value listed as unused");
        if(unused.length>0) {
            int original=unused[0];unused[0]=-1;
            check(view.unused()[0]==original,"Mutable palette escaped");
        }
    }
    static void historyBound() {
        // Directly exercise the same production pure history policy. Actual
        // engine-evaluated commit/undo is tested separately in all four bands.
        NumericPracticeCoordinator.History history=new NumericPracticeCoordinator.History();
        for(int i=0;i<129;i++) history.remember(new NumericPracticeCoordinator.Edit(i,i,i+1));
        for(int i=128;i>=1;i--) {
            NumericPracticeCoordinator.Edit edit=history.peekLast();
            check(edit!=null&&edit.index==i&&edit.before==i&&edit.after==i+1,"History ordering or cap differs");
            history.removeLast();
        }
        check(history.isEmpty(),"History retained more than 128 edits");
        history.remember(new NumericPracticeCoordinator.Edit(0,null,1));history.clear();
        check(history.isEmpty(),"History clear failed");
    }
    public static void main(String[] args) throws Exception {
        historyBound();Path root=Files.createTempDirectory("pancha-knight-coordinator-");int tested=0,geometryConflict=0;
        try {
            ExtraPracticeWire wire=new ExtraPracticeWire();
            for(String band:new String[]{"beginner","easy","medium","hard"}) {
                Path directory=Files.createDirectory(root.resolve(band));
                NativeExtraPracticeStoreSmoke.HostBackend backend=new NativeExtraPracticeStoreSmoke.HostBackend(directory,KNIGHT);
                KnightPracticeCoordinator c=knight(wire,backend);
                check(c.snapshot().status==NumericPracticeCoordinator.Status.NEEDS_RELOAD&&!c.snapshot().canStart()&&!c.snapshot().canUndo(),
                    "Initial reload fence missing");
                NativeExtraPracticeStoreSmoke.reject(()->c.startNew(band,"42",false),"Created without confirmed absence");
                check(c.reload().status==NumericPracticeCoordinator.Status.MISSING,"Missing not reconciled");
                NumericPracticeCoordinator.ViewState initial=c.startNew(band,"42",false);
                int size=initial.session.board.size,count=size*size;
                check(initial.session.board.family==KNIGHT&&initial.session.board.band.equals(band)&&
                    (size==5||size==6)&&initial.session.board.symbols().length==count&&initial.session.board.playing(),
                    "Wrong actual Turagapada board");
                if("hard".equals(band)) check(!"42".equals(initial.session.board.seed),"Accepted seed failed to advance");
                check(initial.needsReplacementConfirmation()&&!initial.canUndo(),"Initial history not empty");
                checkPalette(initial);
                Integer[] givens=initial.session.board.givens();
                int clue=-1,blank=-1;for(int i=0;i<count;i++) if(givens[i]==null) blank=i;else clue=i;
                check(clue>=0&&blank>=0&&!initial.canEdit(clue)&&initial.canEdit(blank),"Wrong edit eligibility");
                final int locked=clue,editable=blank;int before=backend.writes;
                NativeExtraPracticeStoreSmoke.reject(()->c.edit(locked,null),"Clue edit accepted");
                NativeExtraPracticeStoreSmoke.reject(()->c.edit(editable,count+1),"Unknown symbol accepted");
                NativeExtraPracticeStoreSmoke.reject(()->c.startNew(band,"42",false),"Unconfirmed replacement accepted");
                NativeExtraPracticeStoreSmoke.reject(c::undo,"Empty history undo accepted");
                same(initial,c.edit(editable,null));
                check(before==backend.writes,"Invalid/no-op input changed storage");
                NumericPracticeCoordinator.ViewState changed=c.edit(editable,givens[locked]);
                check(changed.session.entries()[editable].equals(givens[locked])&&changed.session.board.conflicts().length>0&&changed.canUndo(),
                    "Actual duplicate conflict/undo not presented");
                checkPalette(changed);
                NumericPracticeCoordinator.ViewState restored=knight(wire,backend).reload();
                same(changed,restored);check(!restored.canUndo(),"Transient history leaked into saved record");
                same(initial,c.undo());check(!c.snapshot().canUndo(),"Undo history should be empty after restore");
                same(initial,knight(wire,backend).reload());

                // Deliberately enter an unused consecutive value where visible
                // clue geometry makes the knight move impossible. This selects
                // an invalid fixture only; no production solver is duplicated.
                boolean testedGeometry=false;
                for(int i=0;i<count&&!testedGeometry;i++) if(givens[i]==null) {
                    for(int j=0;j<count&&!testedGeometry;j++) if(givens[j]!=null) {
                        int dR=Math.abs(i/size-j/size),dC=Math.abs(i%size-j%size);
                        if((dR==1&&dC==2)||(dR==2&&dC==1)) continue;
                        for(int value:initial.unused()) if(Math.abs(value-givens[j])==1) {
                            NumericPracticeCoordinator.ViewState bad=c.edit(i,value);
                            check(ExtraPracticeBoard.contains(bad.session.board.conflicts(),i),"Illegal consecutive geometry not marked by engine");
                            same(initial,c.undo());geometryConflict++;testedGeometry=true;break;
                        }
                    }
                }
                if("beginner".equals(band)) {
                    // Both families use one directory but distinct real filenames.
                    NativeExtraPracticeStoreSmoke.HostBackend magicFile=new NativeExtraPracticeStoreSmoke.HostBackend(directory,MAGIC);
                    MagicPracticeCoordinator magic=new MagicPracticeCoordinator(wire,new ExtraPracticeStore(MAGIC,wire,magicFile));
                    check(magic.reload().status==NumericPracticeCoordinator.Status.MISSING,"Knight record collided with Magic file");
                    NumericPracticeCoordinator.ViewState magicInitial=magic.startNew("beginner","12345",false);
                    byte[] magicBytes=magicFile.read();
                    NativeExtraPracticeStoreSmoke.reject(()->new KnightPracticeCoordinator(wire,new ExtraPracticeStore(MAGIC,wire,magicFile)),
                        "Wrong family store accepted");
                    KnightPracticeCoordinator stale=knight(wire,backend);same(initial,stale.reload());
                    changed=c.edit(editable,givens[locked]);
                    NativeExtraPracticeStoreSmoke.reject(()->stale.edit(editable,1),"Stale coordinator wrote newer state");
                    check(stale.snapshot().status==NumericPracticeCoordinator.Status.NEEDS_RELOAD&&!stale.snapshot().canUndo(),"Stale coordinator not fenced");
                    same(changed,stale.reload());same(magicInitial,magic.reload());
                    check(Arrays.equals(magicBytes,magicFile.read()),"Knight input changed Magic bytes");

                    backend.failAfterRename=true;
                    NativeExtraPracticeStoreSmoke.reject(c::undo,"Uncertain undo adopted");
                    backend.failAfterRename=false;
                    check(c.snapshot().status==NumericPracticeCoordinator.Status.NEEDS_RELOAD&&!c.snapshot().canUndo(),
                        "Uncertain commit did not fence history");
                    same(initial,c.reload());check(!c.snapshot().canUndo(),"History resumed after reload");
                    byte[] damage={1,2,3};backend.put(damage);
                    check(c.reload().status==NumericPracticeCoordinator.Status.MALFORMED,"Damage treated as playable");
                    NativeExtraPracticeStoreSmoke.reject(()->c.startNew(band,"42",false),"Damage replaced silently");
                    check(Arrays.equals(damage,backend.read()),"Damage changed");
                    same(initial,c.startNew(band,"42",true));
                    KnightPracticeCoordinator unavailable=knight(new ExtraPracticeWire(request->null),backend);
                    byte[] exact=backend.read();NativeExtraPracticeStoreSmoke.reject(unavailable::reload,"Unavailable engine adopted");
                    check(!unavailable.snapshot().canStart()&&Arrays.equals(exact,backend.read()),"Unavailable engine allowed write");
                    // Multiple genuine committed edits are undone in LIFO order.
                    NumericPracticeCoordinator.ViewState first=c.edit(editable,givens[locked]);
                    same(initial,c.edit(editable,null));
                    same(first,c.undo());same(initial,c.undo());
                    check(!c.snapshot().canUndo(),"Committed history not exhausted");
                    same(c.snapshot(),knight(wire,backend).reload());
                    check(Arrays.equals(magicBytes,magicFile.read()),"Knight history changed Magic save");
                }
                tested++;
                System.out.println("Turagapada "+band+" "+size+"x"+size+" accepted="+initial.session.board.seed+
                    ": actual committed edit, palette, undo and replay passed");
            }
            check(tested==4&&geometryConflict>0,"Missing supported bands or actual illegal geometry check");
        } finally {
            try(java.util.stream.Stream<Path> paths=Files.walk(root)) {
                for(Path path:(Iterable<Path>)paths.sorted(java.util.Comparator.reverseOrder())::iterator) Files.delete(path);
            }
        }
        System.out.println("Turagapada coordinator: 4/4 actual bands, calibrated seed and family isolation, durable input + bounded transient undo passed. No UI or Android runtime claimed.");
    }
}
