package com.mohanpednekar.panchatarka;
import java.util.Arrays;
import java.util.HashSet;
import java.security.MessageDigest;
import java.nio.charset.StandardCharsets;
import com.mohanpednekar.puzzlemechanics.PuzzleMechanicsNative;

public final class NativeExtraPracticeSmoke {
    interface Checked { void run() throws Exception; }
    static void check(boolean value,String message) { if(!value) throw new AssertionError(message); }
    static void reject(Checked action,String message) throws Exception {
        try { action.run(); } catch (IllegalArgumentException|IllegalStateException|org.json.JSONException|java.nio.charset.CharacterCodingException e) { return; }
        throw new AssertionError(message);
    }
    static void equal(ExtraPracticeSession a,ExtraPracticeSession b) {
        check(a.board.sameVisibleState(b.board),"Actual display parity");
        check(Arrays.equals(a.entries(),b.entries())&&Arrays.equals(a.inputs(),b.inputs()),"Input replay parity");
    }
    static ExtraPracticeSession find(ExtraPracticeWire wire,ExtraPracticeWire.Family family,String band) throws Exception {
        if(family.numeric) {
            String seed=family==ExtraPracticeWire.Family.MAGIC?("medium".equals(band)?"3233525438824603705":"hard".equals(band)?"12648430":"expert".equals(band)?"6674314954967342638":"12345"):family==ExtraPracticeWire.Family.PYRAMID?"7":"42";
            return ExtraPracticeSession.generate(wire,family,band,seed);
        }
        for(int seed=1;seed<=256;seed++) {
            try { return ExtraPracticeSession.generate(wire,family,band,Integer.toString(seed)); }
            catch(IllegalArgumentException e) { if(!e.getMessage().contains("unavailable")) throw e; }
        }
        throw new AssertionError("No generated tactical root");
    }
    static byte[] changeLine(byte[] bytes,int line,String value) throws Exception {
        String[] lines=new String(bytes,StandardCharsets.US_ASCII).split("\n",-1);
        lines[line]=value;
        String body=String.join("\n",Arrays.copyOf(lines,7))+"\n";
        byte[] digest=MessageDigest.getInstance("SHA-256").digest(body.getBytes(StandardCharsets.US_ASCII));
        StringBuilder checksum=new StringBuilder();
        for(byte b:digest) checksum.append(String.format(java.util.Locale.ROOT,"%02x",b&255));
        return (body+"sha256:"+checksum+"\n").getBytes(StandardCharsets.US_ASCII);
    }
    static ExtraPracticeRecord recordRoundTrip(ExtraPracticeWire wire,ExtraPracticeSession session) throws Exception {
        ExtraPracticeRecord record=ExtraPracticeRecord.from(session);
        ExtraPracticeWire.Family family=session.board.family;
        byte[] bytes=record.encode();
        ExtraPracticeRecord decoded=ExtraPracticeRecord.decode(family,bytes);
        check(record.equals(decoded)&&record.hashCode()==decoded.hashCode(),"Canonical record equality");
        check(decoded.family==family&&decoded.recipe==family.recipe&&decoded.band.equals(session.board.band)&&
            decoded.seed.equals(session.board.seed),"Exact saved family, recipe, band and accepted seed");
        equal(session,decoded.restore(wire));
        byte[] corrupt=bytes.clone(); corrupt[corrupt.length-2]=(byte)(corrupt[corrupt.length-2]=='0'?'1':'0');
        reject(()->ExtraPracticeRecord.decode(family,corrupt),"Corrupt checksum accepted");
        reject(()->ExtraPracticeRecord.decode(family,Arrays.copyOf(bytes,bytes.length-1)),"Truncated record accepted");
        reject(()->ExtraPracticeRecord.decode(family,new byte[ExtraPracticeRecord.MAX_BYTES+1]),"Oversized record accepted");
        reject(()->ExtraPracticeRecord.decode(family,changeLine(bytes,0,"EXTRA-PRACTICE/1")),"Wrong schema accepted");
        reject(()->ExtraPracticeRecord.decode(family,changeLine(bytes,2,Integer.toString(family.recipe+1))),"Wrong recipe accepted");
        reject(()->ExtraPracticeRecord.decode(family,changeLine(bytes,3,"impossible")),"Wrong band accepted");
        reject(()->ExtraPracticeRecord.decode(family,changeLine(bytes,4,"01")),"Noncanonical seed accepted");
        reject(()->ExtraPracticeRecord.decode(family,changeLine(bytes,4,"18446744073709551616")),"Overflow seed accepted");
        reject(()->ExtraPracticeRecord.decode(family,changeLine(bytes,5,family.numeric?"inputs":"entries")),"Wrong input kind accepted");
        reject(()->ExtraPracticeRecord.decode(family,changeLine(bytes,6,family.numeric?"01":"00")),"Noncanonical value accepted");
        reject(()->ExtraPracticeRecord.decode(family,changeLine(bytes,6,family.numeric?"0":"24")),"Out-of-range value accepted");
        reject(()->ExtraPracticeRecord.decode(family,changeLine(bytes,6,family.numeric?Integer.toString(family.maxEntry()+1):"-")),"Wrong typed input accepted");
        reject(()->ExtraPracticeRecord.decode(family,changeLine(bytes,6,family.numeric?"":String.join(",",java.util.Collections.nCopies(family.historyLimit(session.board.band)+1,"0")))),"Wrong bound accepted");
        for(ExtraPracticeWire.Family other:ExtraPracticeWire.Family.values()) if(other!=family)
            reject(()->ExtraPracticeRecord.decode(other,bytes),"Cross-family adoption accepted");
        byte[] junk=bytes.clone(); junk[0]=(byte)0xff;
        reject(()->ExtraPracticeRecord.decode(family,junk),"Non-ASCII record accepted");
        reject(()->decoded.restore(new ExtraPracticeWire(request->null)),"Unavailable engine adopted");
        bytes[0]='X';
        check(record.equals(decoded),"Caller-owned bytes mutated decoded record");
        if(family.numeric) {
            check(decoded.inputs()==null,"Numeric record carried tactical values");
            Integer[] copy=decoded.entries(); copy[0]=copy[0]==null?1:null;
        } else {
            check(decoded.entries()==null,"Tactical record carried numeric values");
            int[] copy=decoded.inputs(); if(copy.length>0) copy[0]=-1;
        }
        check(record.equals(decoded),"Record accessor leaked mutable state");
        return record;
    }
    // Test-only independent search over the five base digits; never included in app sources.
    static void provePyramid(ExtraPracticeWire wire,ExtraPracticeSession initial) throws Exception {
        Integer[] givens=initial.board.givens(),solution=null;
        int witnesses=0;
        for(int code=0;code<59049;code++) {
            Integer[] values=new Integer[15];int rest=code;
            for(int i=10;i<15;i++) {values[i]=rest%9+1;rest/=9;}
            for(int row=3;row>=0;row--) for(int col=0;col<=row;col++) {
                int top=row*(row+1)/2+col; values[top]=values[top+row+1]+values[top+row+2];
            }
            boolean match=true;for(int i=0;i<15;i++) if(givens[i]!=null&&!givens[i].equals(values[i])) {match=false;break;}
            if(match) {witnesses++;solution=values;}
        }
        check(witnesses==1,"Independent base-digit proof produced one solution");
        ExtraPracticeSession current=initial;int blank=-1;
        for(int i=0;i<15;i++) if(givens[i]==null) {blank=i;current=current.edit(i,solution[i]);}
        check(current.board.solved()&&!current.board.playing(),"Real rule completion");
        recordRoundTrip(wire,current);
        final int open=blank;
        Integer[] wrong=solution.clone();wrong[open]=wrong[open]==144?143:wrong[open]+1;
        ExtraPracticeBoard conflict=wire.numeric(initial.board.family,initial.board.band,initial.board.seed,wrong);
        check(!conflict.solved()&&ExtraPracticeBoard.contains(conflict.conflicts(),open),"Real pyramid conflict");
        ExtraPracticeWire badGeometry=new ExtraPracticeWire(bytes->{
            String raw=new String(PuzzleMechanicsNative.handlePracticeV2(bytes),StandardCharsets.UTF_8);
            return raw.replace("\"rows\":5","\"rows\":4").getBytes(StandardCharsets.UTF_8);
        });
        reject(()->badGeometry.generate(initial.board.family,initial.board.band,initial.board.seed),"Wrong pyramid geometry adopted");
    }
    // Exercise every generated preview level through the actual JNI reducer,
    // not a second hand-enumerated list. A new admitted band must really replay.
    static void proveGeneratedPreviewBands(ExtraPracticeWire wire) throws Exception {
        int count=0;
        for(ExtraPracticeWire.Family family:ExtraPracticeWire.Family.values()){
            if(ProductPracticeBands.bands(family.productFamily()).length>0)continue;
            check(family.bands().length>0,"Preview family has no admitted bands");
            for(String band:family.bands()){
                ExtraPracticeSession root=find(wire,family,band),changed;
                if(family.numeric){
                    int index=Arrays.asList(root.board.givens()).indexOf(null);
                    check(index>=0,"No editable numeric cell");
                    changed=root.edit(index,1);
                }else if(family.typedMoves()){
                    ExtraPracticeWire.Move move=root.board.leap.moves()[0];
                    changed=root.hop(move.from,move.to);
                }else{
                    changed=root.play(root.board.legal()[0]);
                }
                ExtraPracticeRecord record=ExtraPracticeRecord.from(changed);
                ExtraPracticeSession restored=ExtraPracticeRecord.decode(family,record.encode()).restore(wire);
                equal(changed,restored);
                check(Arrays.equals(changed.moves(),restored.moves()),"Typed move replay changed");
                check(restored.board.family==family&&restored.board.band.equals(band),"Preview band identity");
                System.out.println("Generated preview JNI: "+family.productFamily()+"/"+band);
                count++;
            }
        }
        check(count>0,"Missing preview route witnesses");
        System.out.println("Generated preview JNI routes: "+count);
    }
    public static void main(String[] args) throws Exception {
        ExtraPracticeWire wire=new ExtraPracticeWire();
        proveGeneratedPreviewBands(wire);
        int tested=0;
        HashSet<String> names=new HashSet<>();
        for(ExtraPracticeWire.Family family:ExtraPracticeWire.Family.values())
            check(names.add(ExtraPracticeRecord.storageName(family)),"Storage family collision");
        check(!names.contains("loop-practice-v1")&&!names.contains("hunt-practice-v1"),"Graph storage collision");
        for(ExtraPracticeWire.Family family:ExtraPracticeWire.Family.values()) {
                if(family.typedMoves()||family==ExtraPracticeWire.Family.SEED_CAPTURE||family==ExtraPracticeWire.Family.RING_MAZE) continue; // dedicated capture and regional host proofs
            for(String band:new String[]{"beginner","easy","medium","hard","expert"}) {
                if(!family.supports(band)) continue;
                final ExtraPracticeSession initial=find(wire,family,band);
                check(initial.board.playing(),"Generated puzzle starts playable");
                recordRoundTrip(wire,initial);
                if(family==ExtraPracticeWire.Family.KNIGHT&&"hard".equals(band))
                    check(!"42".equals(initial.board.seed),"Actual calibrated accepted seed differs from root");
                if(family.numeric) {
                    Integer[] entries=initial.entries(); int given=-1,blank=-1;
                    for(int i=0;i<entries.length;i++) if(entries[i]!=null&&given<0) given=i; else if(entries[i]==null&&blank<0) blank=i;
                    check(given>=0&&blank>=0,"Actual generated given and blank");
                    if(family==ExtraPracticeWire.Family.PYRAMID) provePyramid(wire,initial);
                    final int locked=given,editable=blank;
                    reject(()->initial.edit(locked,null),"Locked entry accepted");
                    ExtraPracticeSession changed=initial.edit(editable,entries[locked]);
                    check(changed.entries()[editable].equals(entries[locked])&&(family==ExtraPracticeWire.Family.PYRAMID||changed.board.conflicts().length>0)&&!changed.board.solved(),"Actual conflict not fake no-op");
                    ExtraPracticeSession reopened=ExtraPracticeSession.reopenNumeric(wire,family,band,changed.board.seed,changed.entries());
                    equal(changed,reopened); equal(initial,changed.edit(editable,null));
                    ExtraPracticeRecord saved=recordRoundTrip(wire,changed);
                    String[] invalid=new String(saved.encode(),StandardCharsets.US_ASCII).split("\n",-1)[6].split(",",-1);
                    invalid[locked]="-";
                    ExtraPracticeRecord lockedRecord=ExtraPracticeRecord.decode(family,
                        changeLine(saved.encode(),6,String.join(",",invalid)));
                    reject(()->lockedRecord.restore(wire),"Checksummed changed given adopted");
                    ExtraPracticeRecord shortRecord=ExtraPracticeRecord.decode(family,changeLine(saved.encode(),6,"-"));
                    reject(()->shortRecord.restore(wire),"Checksummed wrong geometry adopted");
                    if(family==ExtraPracticeWire.Family.KNIGHT&&"hard".equals(band)) {
                        ExtraPracticeRecord rootRecord=ExtraPracticeRecord.decode(family,changeLine(saved.encode(),4,"42"));
                        reject(()->rootRecord.restore(wire),"Unaccepted root seed advanced on restore");
                    }
                    Integer[] copied=changed.entries(); copied[editable]=null; check(changed.entries()[editable]!=null,"Entries defensive copy");
                    Integer[] corrupt=changed.entries(); corrupt[locked]=null;
                    reject(()->ExtraPracticeSession.reopenNumeric(wire,family,band,changed.board.seed,corrupt),"Corrupt given adopted");
                } else {
                    int[] legal=initial.board.legal(); check(legal.length>0,"Actual legal input"); int selected=legal[0];
                    ExtraPracticeSession changed=initial.play(selected);
                    check(changed.inputs().length==1&&changed.board.remaining<initial.board.remaining,"Actual turn accepted");
                    check(!initial.board.sameVisibleState(changed.board),"Tactical board changed");
                    equal(changed,ExtraPracticeSession.reopenTactical(wire,family,band,changed.board.seed,changed.inputs()));
                    equal(initial,changed.undoTactical());
                    ExtraPracticeRecord saved=recordRoundTrip(wire,changed);
                    for(int point=0;point<(family==ExtraPracticeWire.Family.RELAY?7:24);point++)
                        if(!ExtraPracticeBoard.contains(legal,point)) {
                            ExtraPracticeRecord illegal=ExtraPracticeRecord.decode(family,changeLine(saved.encode(),6,Integer.toString(point)));
                            reject(()->illegal.restore(wire),"Checksummed illegal move adopted");
                            break;
                        }
                    int[] copy=changed.inputs();copy[0]=-1;check(changed.inputs()[0]==selected,"History defensive copy");
                    reject(()->initial.play(-1),"Illegal input accepted");
                    if(changed.board.playing()) {
                        ExtraPracticeSession next=changed;
                        while(next.board.playing()&&next.inputs().length<family.historyLimit(band))next=next.play(next.board.legal()[0]);
                        final ExtraPracticeSession finalTurn=next;
                        check(!finalTurn.board.playing(),"Actual within-budget terminal");
                        equal(finalTurn,ExtraPracticeSession.reopenTactical(wire,family,band,finalTurn.board.seed,finalTurn.inputs()));
                        recordRoundTrip(wire,finalTurn);
                        reject(()->finalTurn.play(0),"Terminal move accepted");
                    } else reject(()->changed.play(0),"Terminal move accepted");
                }
                ExtraPracticeWire tampered=new ExtraPracticeWire(bytes -> {
                    String json=new String(PuzzleMechanicsNative.handlePracticeV2(bytes),StandardCharsets.UTF_8);
                    return json.replace("\"schemaVersion\":2","\"schemaVersion\":\"2\"").getBytes(StandardCharsets.UTF_8);
                });
                reject(()->tampered.generate(family,band,initial.board.seed),"Wrong schema coercion accepted");
                ExtraPracticeWire leaked=new ExtraPracticeWire(bytes -> {
                    String json=new String(PuzzleMechanicsNative.handlePracticeV2(bytes),StandardCharsets.UTF_8);
                    return ("{\"solution\":[1],"+json.substring(1)).getBytes(StandardCharsets.UTF_8);
                });
                reject(()->leaked.generate(family,band,initial.board.seed),"Answer-bearing response adopted");
                ExtraPracticeWire trailing=new ExtraPracticeWire(bytes -> {
                    String json=new String(PuzzleMechanicsNative.handlePracticeV2(bytes),StandardCharsets.UTF_8);
                    return (json+"{\"solution\":[1]}").getBytes(StandardCharsets.UTF_8);
                });
                reject(()->trailing.generate(family,band,initial.board.seed),"Trailing answer object ignored");
                ExtraPracticeWire duplicate=new ExtraPracticeWire(bytes -> {
                    String json=new String(PuzzleMechanicsNative.handlePracticeV2(bytes),StandardCharsets.UTF_8);
                    return ("{\"schemaVersion\":2,"+json.substring(1)).getBytes(StandardCharsets.UTF_8);
                });
                reject(()->duplicate.generate(family,band,initial.board.seed),"Duplicate key ignored");
                ExtraPracticeWire lenient=new ExtraPracticeWire(bytes -> {
                    String json=new String(PuzzleMechanicsNative.handlePracticeV2(bytes),StandardCharsets.UTF_8);
                    return ("/* ignored */"+json).getBytes(StandardCharsets.UTF_8);
                });
                reject(()->lenient.generate(family,band,initial.board.seed),"Lenient framing accepted");
                ExtraPracticeWire malformedUtf=new ExtraPracticeWire(bytes -> {
                    byte[] json=PuzzleMechanicsNative.handlePracticeV2(bytes);
                    byte[] malformed=Arrays.copyOf(json,json.length+2);
                    malformed[json.length]=(byte)0xC3;malformed[json.length+1]=(byte)0x28;
                    return malformed;
                });
                reject(()->malformedUtf.generate(family,band,initial.board.seed),"Malformed UTF8 accepted");
                ExtraPracticeWire stale=new ExtraPracticeWire(bytes -> {
                    String json=new String(PuzzleMechanicsNative.handlePracticeV2(bytes),StandardCharsets.UTF_8);
                    return json.replace("\"seed\":\""+initial.board.seed+"\"","\"seed\":\"0\"").getBytes(StandardCharsets.UTF_8);
                });
                if(!"0".equals(initial.board.seed)) {
                    if(family.numeric) reject(()->stale.numeric(family,band,initial.board.seed,initial.entries()),"Wrong accepted seed adopted");
                    else reject(()->stale.tactical(family,band,initial.board.seed,new int[0]),"Wrong accepted seed adopted");
                }
                tested++;System.out.println(family.wire+" "+band+" seed="+initial.board.seed+" actual JNI/replay passed");
            }
        }
        check(tested==17,"All supported routes exercised");
        reject(()->wire.generate(ExtraPracticeWire.Family.MAGIC,"legendary","1"),"Unsupported band accepted");
        reject(()->wire.generate(ExtraPracticeWire.Family.MAGIC,"beginner","18446744073709551616"),"Invalid unsigned seed accepted");
        System.out.println("Actual V2 JNI adapter: 17/17 supported family-band routes, locked entries, visible moves, replay, rejection and terminal freeze passed; canonical input-only record and actual restore exercised for all 17 routes.");
    }
}
