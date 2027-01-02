package com.mohanpednekar.panchatarka;

import java.util.Arrays;

/** Off-UI-thread adapter; every candidate is real engine output before commit. */
final class GraphPracticeSession {
    final GraphPracticeRecord record;
    final GraphPracticeBoard initial;
    final GraphPracticeBoard visible;

    private GraphPracticeSession(GraphPracticeRecord record, GraphPracticeBoard initial, GraphPracticeBoard visible) {
        this.record = record; this.initial = initial; this.visible = visible;
    }
    static GraphPracticeSession generate(GraphPracticeTransport.Family family, String difficulty, String seed) throws Exception {
        GraphPracticeBoard initial = GraphPracticeBoard.parse(
                GraphPracticeTransport.generate(family, difficulty, seed), family, difficulty, seed);
        GraphPracticeRecord record = family == GraphPracticeTransport.Family.LOOP
            ? GraphPracticeRecord.loop(difficulty, seed, initial.fixed)
            : GraphPracticeRecord.hunt(difficulty, seed, new GraphPracticeTransport.Move[0]);
        return evaluate(record, initial);
    }
    static GraphPracticeSession restore(GraphPracticeRecord record) throws Exception {
        final GraphPracticeBoard initial;
        try {
            initial = GraphPracticeBoard.parse(GraphPracticeTransport.generate(
                    record.family, record.difficulty, record.seed), record.family, record.difficulty, record.seed);
        } catch (GraphPracticeBoard.Rejected unavailable) {
            // Generation failure is not evidence of incompatible input.
            throw new IllegalStateException("Could not recover actual graph", unavailable);
        }
        return evaluate(record, initial);
    }
    GraphPracticeSession candidate(GraphPracticeRecord next) throws Exception {
        if (record.family != next.family || !record.difficulty.equals(next.difficulty) || !record.seed.equals(next.seed)) {
            throw new IllegalArgumentException("Candidate graph identity changed");
        }
        return evaluate(next, initial);
    }
    private static GraphPracticeSession evaluate(GraphPracticeRecord record, GraphPracticeBoard initial) throws Exception {
        if (record.family == GraphPracticeTransport.Family.LOOP) {
            Boolean[] links = record.links();
            for (int i = 0; i < links.length; i++) {
                if (initial.fixed[i] != null && !initial.fixed[i].equals(links[i])) {
                    throw new GraphPracticeBoard.Rejected("invalidInput");
                }
            }
        }
        GraphPracticeBoard visible = GraphPracticeBoard.parse(record.evaluate(), record.family, record.difficulty, record.seed);
        GraphPracticeBoard.requireSamePuzzle(initial, visible);
        return new GraphPracticeSession(record, initial, visible);
    }
    GraphPracticeRecord cycle(int edge) {
        if (record.family != GraphPracticeTransport.Family.LOOP || !visible.playing() ||
                edge < 0 || edge >= initial.fixed.length || initial.fixed[edge] != null) return null;
        Boolean[] links = record.links();
        links[edge] = links[edge] == null ? Boolean.TRUE : links[edge] ? Boolean.FALSE : null;
        return GraphPracticeRecord.loop(record.difficulty, record.seed, links);
    }
    GraphPracticeRecord move(int from, int to) {
        if (record.family != GraphPracticeTransport.Family.HUNT || !visible.playing() ||
                visible.remaining <= 0) return null;
        boolean legal = false;
        for (GraphPracticeTransport.Move m : visible.legal) if (m.from == from && m.to == to) legal = true;
        if (!legal) return null;
        GraphPracticeTransport.Move[] old = record.moves();
        if (old.length >= GraphPracticeTransport.huntTurns(record.difficulty)) return null;
        GraphPracticeTransport.Move[] moves = Arrays.copyOf(old, old.length + 1);
        moves[old.length] = new GraphPracticeTransport.Move(from, to);
        return GraphPracticeRecord.hunt(record.difficulty, record.seed, moves);
    }
    GraphPracticeRecord undoHunt() {
        if (record.family != GraphPracticeTransport.Family.HUNT || visible.solved()) return null;
        GraphPracticeTransport.Move[] moves = record.moves();
        return moves.length == 0 ? null : GraphPracticeRecord.hunt(record.difficulty, record.seed,
                Arrays.copyOf(moves, moves.length - 1));
    }
}
