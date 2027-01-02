package com.mohanpednekar.panchatarka;
import java.nio.charset.StandardCharsets;
import java.util.Arrays;
import org.json.JSONObject;
import org.json.JSONArray;
import static com.mohanpednekar.panchatarka.NativeExtraPracticeSmoke.*;
public final class NativeExpandedPublicBandsSmoke {
    public static void main(String[] args)throws Exception{
        // Original B/E routes stay V1, with exactly the existing record form.
        for(String band:new String[]{"beginner","easy","medium","hard"}){
            String found=null,seed=null;
            for(int n=1;n<=64;n++){
                String candidate=Integer.toString(n);
                String raw=SquarePracticeTransport.generate(band,candidate);
                if(new JSONObject(raw).has("error"))continue;
                found=raw;seed=candidate;break;
            }
            check(found!=null,"Actual Sarvatobhadra qualified board");
            JSONObject r=new JSONObject(found);
            check(r.getInt("schemaVersion")==SquarePracticeTransport.schema(band),"Correct schema for band");
            JSONArray given=r.getJSONObject("square").getJSONArray("givens");
            int[] entries=new int[16];for(int i=0;i<16;i++)if(!given.isNull(i))entries[i]=given.getInt(i);
            PracticeRecord record=new PracticeRecord(band,seed,entries);
            check(record.equals(PracticeRecord.decode(record.encode())),"Exact recipe-1 record restore");
            check(found.equals(SquarePracticeTransport.evaluate(band,seed,entries)),"Actual square replay");
            System.out.println("Sarvatobhadra "+band+" actual recipe-1 replay and record.");
        }
        GraphPracticeTransport.Family family=GraphPracticeTransport.Family.HUNT;
        GraphPracticeSession hunt=GraphPracticeSession.generate(family,"medium","1");
        check(hunt.visible.remaining==3,"Three actual turns");
        GraphPracticeSession current=hunt;
        while(current.visible.playing()&&current.record.moves().length<3){
            GraphPracticeTransport.Move move=current.visible.legal[0];
            GraphPracticeRecord next=current.move(move.from,move.to);
            check(next!=null,"Actual visible legal hunt input");
            current=current.candidate(next);
            check(current!=null,"Actual visible legal hunt input");
            check(current.record.equals(GraphPracticeRecord.decode(family,current.record.encode())),"Exact hunt record");
            GraphPracticeSession restored=GraphPracticeSession.restore(current.record);
            check(restored.visible.remaining==current.visible.remaining,"Actual hunt replay");
        }
        check(!current.visible.playing(),"Three-turn terminal");
        reject(()->GraphPracticeTransport.generate(GraphPracticeTransport.Family.LOOP,"medium","1"),"Unqualified loop");
        System.out.println("Hunt medium actual V2 replay with unchanged recipe and durable record.");
    }
}
