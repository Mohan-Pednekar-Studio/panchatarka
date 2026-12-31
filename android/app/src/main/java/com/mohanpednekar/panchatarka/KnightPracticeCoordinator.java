package com.mohanpednekar.panchatarka;

/** Turagapada (तुरगपद) numeric knight's tour practice. The internal Activity
 * uses the actual V2 engine for geometry and rules. */
final class KnightPracticeCoordinator extends NumericPracticeCoordinator {
    KnightPracticeCoordinator(ExtraPracticeWire wire,ExtraPracticeStore store) {
        super(ExtraPracticeWire.Family.KNIGHT,wire,store);
    }
    @Override protected boolean supportsSize(int size) { return size==5||size==6; }
}
