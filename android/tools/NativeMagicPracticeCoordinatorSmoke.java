package com.mohanpednekar.panchatarka;

import java.nio.file.Files;
import java.nio.file.Path;
import java.util.Arrays;

/** Actual JNI with a host atomic-rename backend; no Android Activity proof. */
public final class NativeMagicPracticeCoordinatorSmoke {
    static final ExtraPracticeWire.Family FAMILY=ExtraPracticeWire.Family.MAGIC;
    static void check(boolean result,String reason) { if(!result) throw new AssertionError(reason); }
    static void same(MagicPracticeCoordinator.ViewState a,MagicPracticeCoordinator.ViewState b) {
        check(a.status==b.status,"Unexpected coordinator status");
        NativeExtraPracticeStoreSmoke.same(a.session,b.session);
    }
    static MagicPracticeCoordinator coordinator(ExtraPracticeWire wire,NativeExtraPracticeStoreSmoke.HostBackend backend) {
        return new MagicPracticeCoordinator(wire,new ExtraPracticeStore(FAMILY,wire,backend));
    }
    static int[] solveFixture(Integer[] givens) {
        // Test-only mathematical 3x3 example matched to visible clues. The
        // app neither imports this fixture nor reconstructs an answer.
        int[] loShu={8,1,6,3,5,7,4,9,2};
        for(int transform=0;transform<8;transform++) {
            int[] values=new int[9];
            for(int r=0;r<3;r++) for(int c=0;c<3;c++) {
                int y=r,x=c;if((transform&4)!=0) x=2-x;
                for(int turn=0;turn<(transform&3);turn++) { int t=y;y=x;x=2-t; }
                values[r*3+c]=loShu[y*3+x];
            }
            boolean match=true;for(int i=0;i<9;i++) if(givens[i]!=null&&givens[i]!=values[i]) match=false;
            if(match) return values;
        }
        throw new AssertionError("No compatible 3x3 test fixture");
    }
    public static void main(String[] args) throws Exception {
        Path root=Files.createTempDirectory("pancha-magic-coordinator-");
        try {
            ExtraPracticeWire wire=new ExtraPracticeWire();
            for(String band:new String[]{"beginner","easy"}) {
                Path directory=Files.createDirectory(root.resolve(band));
                NativeExtraPracticeStoreSmoke.HostBackend backend=new NativeExtraPracticeStoreSmoke.HostBackend(directory,FAMILY);
                MagicPracticeCoordinator c=coordinator(wire,backend);
                check(c.snapshot().status==MagicPracticeCoordinator.Status.NEEDS_RELOAD&&!c.snapshot().canStart(),"Initial write fence missing");
                NativeExtraPracticeStoreSmoke.reject(()->c.startNew(band,"12345",false),"Created without verified absence");
                check(c.reload().status==MagicPracticeCoordinator.Status.MISSING,"Missing not reconciled");
                MagicPracticeCoordinator.ViewState initial=c.startNew(band,"12345",false);
                int size=initial.session.board.size,count=size*size;
                check(initial.session.board.family==FAMILY&&size>=3&&size<=5&&
                    initial.session.board.target==size*(count+1)/2&&initial.session.board.band.equals(band)&&
                    initial.session.board.playing(),"Wrong actual visible practice");
                if("easy".equals(band)) check(size>3,"Fixture no longer proves larger calibrated Easy geometry");
                check(initial.needsReplacementConfirmation(),"Replacement confirmation missing");
                int clue=-1,blank=-1;Integer[] givens=initial.session.board.givens();
                for(int i=0;i<count;i++) if(givens[i]==null) blank=i;else clue=i;
                check(clue>=0&&blank>=0&&!initial.canEdit(clue)&&initial.canEdit(blank),"Wrong locked-cell affordance");
                final int locked=clue,editable=blank;int before=backend.writes;
                NativeExtraPracticeStoreSmoke.reject(()->c.edit(locked,null),"Locked clue edited");
                NativeExtraPracticeStoreSmoke.reject(()->c.edit(editable,count+1),"Unknown keypad symbol adopted");
                NativeExtraPracticeStoreSmoke.reject(()->c.startNew(band,"12346",false),"Unconfirmed replacement accepted");
                same(initial,c.snapshot());check(before==backend.writes,"Rejected operation wrote bytes");
                same(initial,c.edit(editable,null));check(before==backend.writes,"No-op wrote bytes");
                MagicPracticeCoordinator.ViewState changed=c.edit(editable,givens[locked]);
                check(changed.session.entries()[editable].equals(givens[locked])&&changed.session.board.conflicts().length>0,
                    "Actual duplicate conflict not presented");
                same(changed,coordinator(wire,backend).reload());same(initial,c.edit(editable,null));
                MagicPracticeCoordinator second=coordinator(wire,backend);same(initial,second.reload());
                c.edit(editable,givens[locked]);
                NativeExtraPracticeStoreSmoke.reject(()->second.edit(editable,1),"Stale screen write accepted");
                check(second.snapshot().status==MagicPracticeCoordinator.Status.NEEDS_RELOAD&&second.snapshot().session==null,
                    "Stale screen retained an editable snapshot");
                same(c.snapshot(),second.reload());c.edit(editable,null);
                backend.failAfterRename=true;
                NativeExtraPracticeStoreSmoke.reject(()->c.edit(editable,givens[locked]),"Uncertain commit presented");
                backend.failAfterRename=false;
                check(c.snapshot().status==MagicPracticeCoordinator.Status.NEEDS_RELOAD&&c.snapshot().session==null,"Failed commit left visible candidate");
                NativeExtraPracticeStoreSmoke.reject(()->c.startNew(band,"12346",true),"Uncertain save replaced");
                same(changed,c.reload());same(initial,c.edit(editable,null));
                // Actual terminal 3x3 replay using ordinary editable values.
                if(size==3) {
                    int[] fixture=solveFixture(givens);MagicPracticeCoordinator.ViewState solved=initial;
                    for(int i=0;i<count;i++) if(givens[i]==null) solved=c.edit(i,fixture[i]);
                    check(solved.session.board.solved()&&!solved.canEdit(editable),"Solved board remained editable");
                    NativeExtraPracticeStoreSmoke.reject(()->c.edit(editable,null),"Terminal edit accepted");
                    same(solved,coordinator(wire,backend).reload());
                }
                MagicPracticeCoordinator.ViewState replacement=c.startNew(band,"12346",true);
                check(replacement.session.board.playing()&&!replacement.session.board.seed.equals(initial.session.board.seed),"Confirmed new puzzle failed");
                byte[] damaged={1,2,3};backend.put(damaged);
                MagicPracticeCoordinator.ViewState malformed=c.reload();
                check(malformed.status==MagicPracticeCoordinator.Status.MALFORMED&&malformed.session==null&&
                    malformed.needsReplacementConfirmation(),"Damaged record not fenced until explicit recovery");
                NativeExtraPracticeStoreSmoke.reject(()->c.startNew(band,"12345",false),"Damage silently replaced");
                check(Arrays.equals(damaged,backend.read()),"Damage changed without approval");
                same(initial,c.startNew(band,"12345",true));
                MagicPracticeCoordinator unavailable=coordinator(new ExtraPracticeWire(request->null),backend);
                byte[] intact=backend.read();
                NativeExtraPracticeStoreSmoke.reject(unavailable::reload,"Unavailable engine exposed data");
                check(!unavailable.snapshot().canStart()&&unavailable.snapshot().session==null,"Unavailable engine permitted replacement");
                check(Arrays.equals(intact,backend.read()),"Unavailable engine changed saved practice");
                System.out.println("Bhadra Ganita "+band+" "+size+"x"+size+": actual JNI coordinator controls, committed replay, "+
                    (size==3?"terminal board, ":"")+"recovery passed");
            }
        } finally {
            try(java.util.stream.Stream<Path> paths=Files.walk(root)) {
                for(Path path:(Iterable<Path>)paths.sorted(java.util.Comparator.reverseOrder())::iterator) Files.delete(path);
            }
        }
        System.out.println("Bhadra Ganita coordinator: 2/2 actual supported bands passed; no Android Activity or route proof.");
    }
}
