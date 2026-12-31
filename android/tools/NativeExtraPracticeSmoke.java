package com.mohanpednekar.panchatarka;
import java.util.Arrays;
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
        if(family.numeric) return ExtraPracticeSession.generate(wire,family,band,family==ExtraPracticeWire.Family.MAGIC?"12345":"42");
        for(int seed=1;seed<=256;seed++) {
            try { return ExtraPracticeSession.generate(wire,family,band,Integer.toString(seed)); }
            catch(IllegalArgumentException e) { if(!e.getMessage().contains("unavailable")) throw e; }
        }
        throw new AssertionError("No generated tactical root");
    }
    public static void main(String[] args) throws Exception {
        ExtraPracticeWire wire=new ExtraPracticeWire();
        int tested=0;
        for(ExtraPracticeWire.Family family:ExtraPracticeWire.Family.values()) {
            for(String band:new String[]{"beginner","easy","medium","hard"}) {
                if(!family.supports(band)) continue;
                final ExtraPracticeSession initial=find(wire,family,band);
                check(initial.board.playing(),"Generated puzzle starts playable");
                if(family==ExtraPracticeWire.Family.KNIGHT&&"hard".equals(band))
                    check(!"42".equals(initial.board.seed),"Actual calibrated accepted seed differs from root");
                if(family.numeric) {
                    Integer[] entries=initial.entries(); int given=-1,blank=-1;
                    for(int i=0;i<entries.length;i++) if(entries[i]!=null&&given<0) given=i; else if(entries[i]==null&&blank<0) blank=i;
                    check(given>=0&&blank>=0,"Actual generated given and blank");
                    final int locked=given,editable=blank;
                    reject(()->initial.edit(locked,null),"Locked entry accepted");
                    ExtraPracticeSession changed=initial.edit(editable,entries[locked]);
                    check(changed.entries()[editable].equals(entries[locked])&&changed.board.conflicts().length>0&&!changed.board.solved(),"Actual conflict not fake no-op");
                    ExtraPracticeSession reopened=ExtraPracticeSession.reopenNumeric(wire,family,band,changed.board.seed,changed.entries());
                    equal(changed,reopened); equal(initial,changed.edit(editable,null));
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
                    int[] copy=changed.inputs();copy[0]=-1;check(changed.inputs()[0]==selected,"History defensive copy");
                    reject(()->initial.play(-1),"Illegal input accepted");
                    if(changed.board.playing()) {
                        ExtraPracticeSession finalTurn=changed.play(changed.board.legal()[0]);
                        check(!finalTurn.board.playing(),"Actual second turn terminal");
                        equal(finalTurn,ExtraPracticeSession.reopenTactical(wire,family,band,finalTurn.board.seed,finalTurn.inputs()));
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
        check(tested==10,"All supported routes exercised");
        reject(()->wire.generate(ExtraPracticeWire.Family.MAGIC,"hard","1"),"Unsupported band accepted");
        reject(()->wire.generate(ExtraPracticeWire.Family.MAGIC,"beginner","18446744073709551616"),"Invalid unsigned seed accepted");
        System.out.println("Actual V2 JNI adapter: 10/10 supported family-band routes, locked entries, visible moves, replay, rejection and terminal freeze passed.");
    }
}
