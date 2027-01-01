package com.mohanpednekar.panchatarka;

import java.util.Arrays;
import java.util.HashSet;
import java.util.Iterator;
import java.util.Set;
import org.json.JSONArray;
import org.json.JSONObject;

/** Immutable display projection; all rules, opponent, conflicts and victory come from JNI. */
final class ExtraPracticeBoard {
    final ExtraPracticeWire.Family family; final String band, seed, status;
    final int size, target, collected, remaining;
    private final int[] symbols, conflicts, pits, held, player, defender, legal, completed;
    private final Integer[] givens;
    private final int[][] lines;
    final LeapProjection leap;
    static final class LeapProjection {
        final int scale,losingCount; final Integer active;
        private final int[][] points,segments;
        private final int[] rings;
        private final ExtraPracticeWire.Move[] moves;
        private LeapProjection(int scale,int[][] points,int[][] segments,int[] rings,
                               ExtraPracticeWire.Move[] moves,int losingCount,Integer active) {
            this.scale=scale;this.points=points;this.segments=segments;this.rings=rings;
            this.moves=moves;this.losingCount=losingCount;this.active=active;
        }
        private static int[][] copy(int[][] rows){int[][] result=new int[rows.length][];for(int i=0;i<rows.length;i++)result[i]=rows[i].clone();return result;}
        int[][] points(){return copy(points);}
        int[][] segments(){return copy(segments);}
        int[] rings(){return rings.clone();}
        ExtraPracticeWire.Move[] moves(){return moves.clone();}
        boolean allows(ExtraPracticeWire.Move move){return Arrays.asList(moves).contains(move);}
        boolean sameGeometry(LeapProjection other){return other!=null&&scale==other.scale&&losingCount==other.losingCount&&
            Arrays.deepEquals(points,other.points)&&Arrays.deepEquals(segments,other.segments)&&Arrays.equals(rings,other.rings);}
        boolean sameState(LeapProjection other){return sameGeometry(other)&&java.util.Objects.equals(active,other.active)&&Arrays.equals(moves,other.moves);}
    }
    private ExtraPracticeBoard(ExtraPracticeWire.Family family, String band, String seed, String status,
        int size, int target, int collected, int remaining, int[] symbols, Integer[] givens, int[] conflicts,
        int[] pits, int[] held, int[] player, int[] defender, int[] legal, int[][] lines, int[] completed) {
        this(family,band,seed,status,size,target,collected,remaining,symbols,givens,conflicts,pits,held,player,defender,legal,lines,completed,null);
    }
    private ExtraPracticeBoard(ExtraPracticeWire.Family family,String band,String seed,String status,
        int size,int target,int collected,int remaining,int[] symbols,Integer[] givens,int[] conflicts,
        int[] pits,int[] held,int[] player,int[] defender,int[] legal,int[][] lines,int[] completed,LeapProjection leap) {
        this.leap=leap;
        this.family=family; this.band=band; this.seed=seed; this.status=status; this.size=size;
        this.target=target; this.collected=collected; this.remaining=remaining;
        this.symbols=symbols; this.givens=givens; this.conflicts=conflicts;
        this.pits=pits; this.held=held; this.player=player; this.defender=defender;
        this.legal=legal; this.lines=lines; this.completed=completed;
    }
    boolean playing() { return "playing".equals(status); }
    boolean solved() { return "won".equals(status); }
    int[] symbols() { return symbols.clone(); } Integer[] givens() { return givens.clone(); }
    int[] conflicts() { return conflicts.clone(); } int[] pits() { return pits.clone(); } int[] held() { return held.clone(); }
    int[] player() { return player.clone(); } int[] defender() { return defender.clone(); } int[] legal() { return legal.clone(); }
    int[] completed() { return completed.clone(); }
    int[][] lines() { int[][] copies=new int[lines.length][]; for (int i=0;i<lines.length;i++) copies[i]=lines[i].clone(); return copies; }
    private static final int[] NONE=new int[0]; private static final Integer[] NO_GIVENS=new Integer[0];
    private static final int[][] NO_LINES=new int[0][];

    static ExtraPracticeBoard parse(String raw, ExtraPracticeWire.Family family, String band, String seed,
                                    boolean acceptNewNumericSeed) throws Exception {
        StrictGraphJson.requireObject(raw);
        JSONObject r=new JSONObject(raw);
        // Android org.json accepts duplicate fields and trailing/lenient JSON.
        // This fixed wire emits compact integer/boolean/ASCII-string JSON in
        // insertion order; an exact compact re-encoding must match every byte.
        // Never admit an ignored second object, duplicate key, comment or
        // alternate representation. The native response remains input-only.
        if (!raw.equals(r.toString())) throw new IllegalStateException("Noncanonical mechanics response");
        integer(r.get("schemaVersion"),2,2);
        if (r.has("error")) {
            keys(r, "schemaVersion","error");
            String reason=text(r.get("error"));
            if (!Arrays.asList("requestTooLarge","invalidRequest","unsupportedSchema","unsupportedRecipe",
                    "unsupportedDifficulty","invalidSeed","invalidInput","unavailable").contains(reason))
                throw new IllegalStateException("Unknown engine failure");
            throw new IllegalArgumentException("Mechanics rejected request: "+reason);
        }
        String payload=family==ExtraPracticeWire.Family.TIGER_TRAP?"tiger":family==ExtraPracticeWire.Family.SEED_CAPTURE?"seedCapture":family==ExtraPracticeWire.Family.RING_MAZE?"maze":family.leap()?"leap":family==ExtraPracticeWire.Family.PYRAMID?"pyramid":family.numeric?"numeric":family==ExtraPracticeWire.Family.RELAY?"relay":"mill";
        keys(r,"schemaVersion","family","recipeVersion","difficulty","seed",payload);
        if (!family.wire.equals(text(r.get("family"))) || integer(r.get("recipeVersion"),family.recipe,family.recipe)!=family.recipe ||
                !band.equals(text(r.get("difficulty")))) throw new IllegalStateException("Wrong mechanics identity");
        String actual=text(r.get("seed")); ExtraPracticeWire.requireSeed(actual);
        if (!actual.equals(seed) && !(acceptNewNumericSeed && family.numeric))
            throw new IllegalStateException("Wrong accepted seed");
        JSONObject b=r.getJSONObject(payload);
        if(family==ExtraPracticeWire.Family.TIGER_TRAP)return parseTiger(b,family,band,actual);
        if(family==ExtraPracticeWire.Family.SEED_CAPTURE)return parseSeedCapture(b,family,band,actual);
        if(family==ExtraPracticeWire.Family.RING_MAZE)return parseMaze(b,family,band,actual);
        if(family.leap()) return parseLeap(b,family,band,actual);
        if (family==ExtraPracticeWire.Family.PYRAMID) {
            keys(b,"rows","maximumValue","givens","sums","conflicts","solved");
            int rows=integer(b.get("rows"),5,5), maximum=integer(b.get("maximumValue"),144,144);
            final int count=15;
            Integer[] givens=new Integer[count]; JSONArray values=b.getJSONArray("givens");
            if(values.length()!=count) throw new IllegalStateException("Wrong pyramid givens size");
            int clueCount=0;for(int i=0;i<count;i++) if(!values.isNull(i)) {givens[i]=integer(values.get(i),1,maximum);clueCount++;}
            if(clueCount!=5) throw new IllegalStateException("Wrong pyramid clue count");
            int[] symbols=new int[maximum]; for(int i=0;i<maximum;i++) symbols[i]=i+1;
            int[] conflicts=ints(b.getJSONArray("conflicts"),0,count,0,count-1,true);
            JSONArray rawSums=b.getJSONArray("sums"); if(rawSums.length()!=10) throw new IllegalStateException("Wrong pyramid sums");
            int[][] sums=new int[10][]; int k=0;
            for(int row=0;row<rows-1;row++) for(int col=0;col<=row;col++) {
                int top=row*(row+1)/2+col; int[] actualSum=ints(rawSums.getJSONArray(k),3,3,0,count-1,true);
                if(!Arrays.equals(actualSum,new int[]{top,top+row+1,top+row+2})) throw new IllegalStateException("Wrong pyramid geometry");
                sums[k++]=actualSum;
            }
            boolean done=flag(b.get("solved")); if(done&&conflicts.length!=0) throw new IllegalStateException("Solved with conflicts");
            return new ExtraPracticeBoard(family,band,actual,done?"won":"playing",rows,0,0,0,
                symbols,givens,conflicts,NONE,NONE,NONE,NONE,NONE,sums,NONE);
        }
        if (family.numeric) {
            if (family==ExtraPracticeWire.Family.MAGIC) keys(b,"size","symbols","target","givens","conflicts","solved");
            else keys(b,"size","symbols","givens","conflicts","solved");
            int n=integer(b.get("size"),2,10), count=n*n;
            int[] symbols=ints(b.getJSONArray("symbols"),count,count,1,100,true);
            Integer[] givens=new Integer[count]; JSONArray values=b.getJSONArray("givens");
            if (values.length()!=count) throw new IllegalStateException("Wrong givens size");
            for (int i=0;i<count;i++) if (!values.isNull(i)) {
                int v=integer(values.get(i),1,100); if (!contains(symbols,v)) throw new IllegalStateException("Unknown given");
                givens[i]=v;
            }
            int[] conflicts=ints(b.getJSONArray("conflicts"),0,count,0,count-1,true);
            boolean done=flag(b.get("solved"));
            if (done && conflicts.length!=0) throw new IllegalStateException("Solved with conflicts");
            int target=family==ExtraPracticeWire.Family.MAGIC?integer(b.get("target"),1,1000):0;
            return new ExtraPracticeBoard(family,band,actual,done?"won":"playing",n,target,0,0,
                symbols,givens,conflicts,NONE,NONE,NONE,NONE,NONE,NO_LINES,NONE);
        }
        String status=text(b.get("status"));
        if (!Arrays.asList("playing","won","failed").contains(status)) throw new IllegalStateException("Invalid tactical status");
        int remaining=integer(b.get("remainingTurns"),0,ExtraPracticeWire.maxTurns(band));
        if ("playing".equals(status) && remaining==0) throw new IllegalStateException("No turns while playing");
        if (family==ExtraPracticeWire.Family.RELAY) {
            keys(b,"pits","held","target","collected","legalPits","remainingTurns","status");
            int[] pits=ints(b.getJSONArray("pits"),14,14,0,84,false), held=ints(b.getJSONArray("held"),2,2,0,84,false);
            int[] legal=ints(b.getJSONArray("legalPits"),0,7,0,6,true); requireLegal(status,legal);
            int target=integer(b.get("target"),1,84), collected=integer(b.get("collected"),0,84);
            return new ExtraPracticeBoard(family,band,actual,status,0,target,collected,remaining,NONE,NO_GIVENS,NONE,
                pits,held,NONE,NONE,legal,NO_LINES,NONE);
        }
        if (b.has("completedLine")) keys(b,"player","defender","legal","lines","completedLine","remainingTurns","status");
        else keys(b,"player","defender","legal","lines","remainingTurns","status");
        int[] player=ints(b.getJSONArray("player"),0,24,0,23,true), defender=ints(b.getJSONArray("defender"),0,24,0,23,true);
        int[] legal=ints(b.getJSONArray("legal"),0,24,0,23,true); requireLegal(status,legal);
        for (int p:player) if (contains(defender,p)||contains(legal,p)) throw new IllegalStateException("Overlapping mill points");
        for (int p:defender) if (contains(legal,p)) throw new IllegalStateException("Occupied legal point");
        JSONArray rawLines=b.getJSONArray("lines");
        if (rawLines.length()!=16) throw new IllegalStateException("Unexpected mill topology");
        int[][] lines=new int[16][]; Set<String> seen=new HashSet<>();
        for (int i=0;i<lines.length;i++) {
            lines[i]=ints(rawLines.getJSONArray(i),3,3,0,23,true);
            int[] sorted=lines[i].clone(); Arrays.sort(sorted);
            if (!seen.add(Arrays.toString(sorted))) throw new IllegalStateException("Duplicate mill line");
        }
        int[] completed=b.has("completedLine")?ints(b.getJSONArray("completedLine"),3,3,0,23,true):NONE;
        if ("won".equals(status)!=(completed.length==3)) throw new IllegalStateException("Invalid completed line");
        if (completed.length>0) {
            boolean matching=false; for (int[] line:lines) if (Arrays.equals(line,completed)) matching=true;
            if (!matching) throw new IllegalStateException("Unrecognized completed line");
            for (int p:completed) if (!contains(player,p)) throw new IllegalStateException("Unowned completed point");
        }
        return new ExtraPracticeBoard(family,band,actual,status,0,0,0,remaining,NONE,NO_GIVENS,NONE,NONE,NONE,
            player,defender,legal,lines,completed);
    }
    // The same immutable point/segment projection supports a goat-pile
    // graph; the counts remain separate and never masquerade as leap stones.
    private static ExtraPracticeBoard parseTiger(JSONObject b,ExtraPracticeWire.Family family,String band,String seed)throws Exception {
        keys(b,"coordinateScale","points","segments","tigers","goats","legal","remainingTurns","status");
        int scale=integer(b.get("coordinateScale"),10000,10000),count=25;
        JSONArray rawPoints=b.getJSONArray("points"),rawSegments=b.getJSONArray("segments");
        if(rawPoints.length()!=count||rawSegments.length()<1||rawSegments.length()>80)throw new IllegalStateException("Wrong tiger geometry");
        int[][] points=new int[count][],segments=new int[rawSegments.length()][];
        Set<String> seen=new HashSet<>();boolean[][] connected=new boolean[count][count];
        for(int i=0;i<count;i++){points[i]=ints(rawPoints.getJSONArray(i),2,2,-scale,scale,false);if(!seen.add(Arrays.toString(points[i])))throw new IllegalStateException("Duplicate tiger point");}
        for(int i=0;i<segments.length;i++){
            segments[i]=ints(rawSegments.getJSONArray(i),2,2,0,count-1,true);
            int x=segments[i][0],y=segments[i][1];if(connected[x][y])throw new IllegalStateException("Duplicate tiger segment");connected[x][y]=connected[y][x]=true;
        }
        // Drawing segments span whole collinear rows/diagonals. Subdivide at
        // their actual point coordinates to validate immediate neighbours.
        boolean[][] neighbours=new boolean[count][count];
        for(int[] line:segments){
            int[] a=points[line[0]],z=points[line[1]];
            java.util.ArrayList<Integer> on=new java.util.ArrayList<>();
            for(int i=0;i<count;i++)if(onSegment(a,z,points[i]))on.add(i);
            on.sort(java.util.Comparator.comparingLong(i->distanceSquared(a,points[i])));
            for(int i=1;i<on.size();i++){int x=on.get(i-1),y=on.get(i);neighbours[x][y]=neighbours[y][x]=true;}
        }
        int[] tigers=ints(b.getJSONArray("tigers"),2,2,0,count-1,true),goats=ints(b.getJSONArray("goats"),count,count,0,5,false);
        int total=Arrays.stream(goats).sum();if(total>20||total==0)throw new IllegalStateException("Invalid goat population");
        for(int tiger:tigers)if(goats[tiger]!=0)throw new IllegalStateException("Overlapping tigers and goats");
        int[] players=java.util.stream.IntStream.range(0,count).filter(i->goats[i]>0).toArray();
        String status=text(b.get("status"));if(!Arrays.asList("playing","won","failed").contains(status))throw new IllegalStateException("Invalid tiger outcome");
        int remaining=integer(b.get("remainingTurns"),0,ExtraPracticeWire.maxTurns(band));
        JSONArray legal=b.getJSONArray("legal");
        if(legal.length()>count*count||("playing".equals(status)!=(legal.length()>0))||("playing".equals(status)&&remaining==0))throw new IllegalStateException("Invalid tiger turns");
        ExtraPracticeWire.Move[] moves=new ExtraPracticeWire.Move[legal.length()];Set<ExtraPracticeWire.Move> unique=new HashSet<>();
        for(int i=0;i<moves.length;i++){
            JSONObject m=legal.getJSONObject(i);keys(m,"from","to");
            int from=integer(m.get("from"),0,count-1),to=integer(m.get("to"),0,count-1);
            ExtraPracticeWire.Move move=new ExtraPracticeWire.Move(from,to);
            if(goats[from]==0||goats[to]!=0||contains(tigers,to)||!neighbours[from][to]||!unique.add(move))throw new IllegalStateException("Invalid tiger legal move");
            moves[i]=move;
        }
        LeapProjection graph=new LeapProjection(scale,points,segments,NONE,moves,0,null);
        return new ExtraPracticeBoard(family,band,seed,status,count,0,0,remaining,NONE,NO_GIVENS,NONE,goats,NONE,players,tigers,NONE,NO_LINES,NONE,graph);
    }
    private static long distanceSquared(int[] a,int[] b){long x=(long)a[0]-b[0],y=(long)a[1]-b[1];return x*x+y*y;}
    private static boolean onSegment(int[] a,int[] b,int[] p){
        long dx=(long)b[0]-a[0],dy=(long)b[1]-a[1],px=(long)p[0]-a[0],py=(long)p[1]-a[1];
        long dot=dx*px+dy*py;return dx*py==dy*px&&dot>=0&&dot<=dx*dx+dy*dy;
    }
    private static ExtraPracticeBoard parseSeedCapture(JSONObject b,ExtraPracticeWire.Family family,String band,String seed)throws Exception{
        keys(b,"seeds","target","taken","legalPits","remainingTurns","status");
        int[] seeds=ints(b.getJSONArray("seeds"),12,12,0,60,false);
        int target=integer(b.get("target"),3,60),taken=integer(b.get("taken"),0,60),remaining=integer(b.get("remainingTurns"),0,ExtraPracticeWire.maxTurns(band));
        String status=text(b.get("status"));if(!Arrays.asList("playing","won","failed").contains(status)||Arrays.stream(seeds).sum()+taken>60||
            ("won".equals(status)!=(taken>=target))||("playing".equals(status)&&remaining==0))throw new IllegalStateException("Invalid seed tactic state");
        int[] legal=ints(b.getJSONArray("legalPits"),0,6,0,5,true);requireLegal(status,legal);
        if("playing".equals(status))for(int i=0;i<6;i++)if(contains(legal,i)!=(seeds[i]>0))throw new IllegalStateException("Invalid legal pit");
        return new ExtraPracticeBoard(family,band,seed,status,12,target,taken,remaining,NONE,NO_GIVENS,NONE,seeds,NONE,NONE,NONE,legal,NO_LINES,NONE);
    }
    private static boolean mazeAdjacent(int x,int y){
        if(x==y)return false;if(x==60||y==60)return Math.min(x,y)>=48;
        return x/12==y/12&&(Math.abs(x%12-y%12)==1||Math.abs(x%12-y%12)==11)||Math.abs(x-y)==12;
    }
    private static ExtraPracticeBoard parseMaze(JSONObject b,ExtraPracticeWire.Family family,String band,String seed)throws Exception{
        keys(b,"rings","sectors","entrance","centre","open","path","legal","solved");
        integer(b.get("rings"),5,5);integer(b.get("sectors"),12,12);integer(b.get("entrance"),0,0);integer(b.get("centre"),60,60);
        JSONArray map=b.getJSONArray("open");if(map.length()!=61)throw new IllegalStateException("Wrong ring topology");
        int[][] open=new int[61][];int edges=0;
        for(int i=0;i<61;i++){
            open[i]=ints(map.getJSONArray(i),1,i==60?1:4,0,60,true);
            for(int j:open[i])if(!mazeAdjacent(i,j))throw new IllegalStateException("Nonadjacent ring passage");
            edges+=open[i].length;
        }
        if(edges!=120)throw new IllegalStateException("Wrong ring edge count");
        boolean[] seen=new boolean[61];java.util.ArrayDeque<Integer> queue=new java.util.ArrayDeque<>();
        queue.add(0);seen[0]=true;int visits=0;
        while(!queue.isEmpty()){int i=queue.remove();visits++;for(int j:open[i]){
            if(!contains(open[j],i))throw new IllegalStateException("One-way ring passage");
            if(!seen[j]){seen[j]=true;queue.add(j);} }}
        if(visits!=61)throw new IllegalStateException("Disconnected ring maze");
        int[] path=ints(b.getJSONArray("path"),1,61,0,60,true);
        if(path[0]!=0)throw new IllegalStateException("Wrong maze entrance");
        for(int i=1;i<path.length;i++)if(!contains(open[path[i-1]],path[i]))throw new IllegalStateException("Closed ring passage");
        boolean done=flag(b.get("solved"));if(done!=(path[path.length-1]==60))throw new IllegalStateException("Invalid maze outcome");
        int[] legal=ints(b.getJSONArray("legal"),0,4,0,60,true);
        if(done?legal.length!=0:!Arrays.equals(legal,open[path[path.length-1]]))throw new IllegalStateException("Inconsistent maze legal moves");
        return new ExtraPracticeBoard(family,band,seed,done?"won":"playing",61,0,0,0,NONE,NO_GIVENS,NONE,NONE,NONE,path,NONE,legal,open,NONE);
    }
    private static ExtraPracticeBoard parseLeap(JSONObject b,ExtraPracticeWire.Family family,String band,String seed) throws Exception {
        if(b.has("active")) keys(b,"coordinateScale","points","segments","rings","player","defender","legal","losingCount","remainingTurns","active","status");
        else keys(b,"coordinateScale","points","segments","rings","player","defender","legal","losingCount","remainingTurns","status");
        int scale=integer(b.get("coordinateScale"),10000,10000), count=family.pointCount();
        JSONArray rawPoints=b.getJSONArray("points"),rawSegments=b.getJSONArray("segments");
        if(rawPoints.length()!=count||rawSegments.length()<1||rawSegments.length()>80)throw new IllegalStateException("Wrong capture geometry");
        int[][] points=new int[count][],segments=new int[rawSegments.length()][];
        Set<String> seen=new HashSet<>();
        for(int i=0;i<count;i++){points[i]=ints(rawPoints.getJSONArray(i),2,2,-scale,scale,false);if(!seen.add(Arrays.toString(points[i])))throw new IllegalStateException("Duplicate board point");}
        seen.clear();
        for(int i=0;i<segments.length;i++){segments[i]=ints(rawSegments.getJSONArray(i),2,2,0,count-1,true);int[] pair=segments[i].clone();Arrays.sort(pair);if(!seen.add(Arrays.toString(pair)))throw new IllegalStateException("Duplicate segment");}
        int ringCount=family==ExtraPracticeWire.Family.PRETWA?3:0;
        int[] rings=ints(b.getJSONArray("rings"),ringCount,ringCount,1,scale,true);
        int[] player=ints(b.getJSONArray("player"),0,count,0,count-1,true),defender=ints(b.getJSONArray("defender"),0,count,0,count-1,true);
        for(int point:player)if(contains(defender,point))throw new IllegalStateException("Overlapping capture stones");
        int losingCount=integer(b.get("losingCount"),family==ExtraPracticeWire.Family.PRETWA?3:0,family==ExtraPracticeWire.Family.PRETWA?3:0);
        String status=text(b.get("status"));if(!Arrays.asList("playing","won","failed").contains(status))throw new IllegalStateException("Invalid capture status");
        int remaining=integer(b.get("remainingTurns"),0,ExtraPracticeWire.maxTurns(band));
        Integer active=b.has("active")?integer(b.get("active"),0,count-1):null;
        if(active!=null&&(!"playing".equals(status)||!contains(player,active)))throw new IllegalStateException("Invalid capture continuation");
        JSONArray legal=b.getJSONArray("legal");
        if(legal.length()>count*count||("playing".equals(status)!=(legal.length()>0))||("playing".equals(status)&&remaining==0))
            throw new IllegalStateException("Inconsistent legal capture moves");
        ExtraPracticeWire.Move[] moves=new ExtraPracticeWire.Move[legal.length()];Set<ExtraPracticeWire.Move> unique=new HashSet<>();
        for(int i=0;i<moves.length;i++){JSONObject m=legal.getJSONObject(i);keys(m,"from","to");
            int from=integer(m.get("from"),0,count-1),to=integer(m.get("to"),0,count-1);
            ExtraPracticeWire.Move move=new ExtraPracticeWire.Move(from,to);
            if(!contains(player,from)||contains(player,to)||contains(defender,to)||active!=null&&active!=from||!unique.add(move))
                throw new IllegalStateException("Invalid legal capture endpoints");
            moves[i]=move;
        }
        LeapProjection projection=new LeapProjection(scale,points,segments,rings,moves,losingCount,active);
        return new ExtraPracticeBoard(family,band,seed,status,count,0,0,remaining,NONE,NO_GIVENS,NONE,NONE,NONE,player,defender,NONE,NO_LINES,NONE,projection);
    }
    void requireSamePuzzle(ExtraPracticeBoard other) {
        if (family!=other.family || !band.equals(other.band)||!seed.equals(other.seed)||size!=other.size||target!=other.target ||
                !Arrays.equals(symbols,other.symbols)||!Arrays.equals(givens,other.givens)||!Arrays.deepEquals(lines,other.lines)||
                (leap==null?other.leap!=null:!leap.sameGeometry(other.leap)))
            throw new IllegalStateException("Replay changed puzzle identity");
    }
    boolean sameVisibleState(ExtraPracticeBoard other) {
        requireSamePuzzle(other);
        return status.equals(other.status) && remaining==other.remaining && collected==other.collected &&
            Arrays.equals(conflicts,other.conflicts) && Arrays.equals(pits,other.pits) && Arrays.equals(held,other.held) &&
            Arrays.equals(player,other.player) && Arrays.equals(defender,other.defender) &&
            Arrays.equals(legal,other.legal) && Arrays.equals(completed,other.completed) &&
            (leap==null?other.leap==null:leap.sameState(other.leap));
    }
    private static void requireLegal(String status,int[] values) {
        if ("playing".equals(status)!=(values.length>0)) throw new IllegalStateException("Inconsistent legal inputs");
    }
    private static void keys(JSONObject o,String... names) {
        Set<String> expected=new HashSet<>(Arrays.asList(names)); Iterator<String> i=o.keys();
        while(i.hasNext()) if(!expected.remove(i.next())) throw new IllegalStateException("Unexpected payload field");
        if(!expected.isEmpty()) throw new IllegalStateException("Missing payload field");
    }
    private static String text(Object o) { if(!(o instanceof String)) throw new IllegalStateException("Expected string"); return (String)o; }
    private static boolean flag(Object o) { if(!(o instanceof Boolean)) throw new IllegalStateException("Expected boolean"); return (Boolean)o; }
    private static int integer(Object o,int min,int max) {
        if(!(o instanceof Integer)&&!(o instanceof Long)) throw new IllegalStateException("Expected exact integer");
        long n=((Number)o).longValue(); if(n<min||n>max) throw new IllegalStateException("Integer out of range"); return (int)n;
    }
    private static int[] ints(JSONArray a,int min,int max,int lo,int hi,boolean unique) throws Exception {
        if(a.length()<min||a.length()>max) throw new IllegalStateException("Wrong array length");
        int[] values=new int[a.length()]; Set<Integer> seen=new HashSet<>();
        for(int i=0;i<values.length;i++) { values[i]=integer(a.get(i),lo,hi); if(unique&&!seen.add(values[i])) throw new IllegalStateException("Duplicate value"); }
        return values;
    }
    static boolean contains(int[] values,int v) { for(int n:values) if(n==v) return true; return false; }
}
