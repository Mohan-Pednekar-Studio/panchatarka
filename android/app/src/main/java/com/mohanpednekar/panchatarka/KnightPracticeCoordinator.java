package com.mohanpednekar.panchatarka;

/** Turagapada (तुरगपद) numeric knight's tour practice. No Android Activity
 * or route is activated; the actual V2 engine owns geometry and rules. */
final class KnightPracticeCoordinator extends NumericPracticeCoordinator {
    KnightPracticeCoordinator(ExtraPracticeWire wire,ExtraPracticeStore store) {
        super(ExtraPracticeWire.Family.KNIGHT,wire,store);
    }
    @Override protected boolean supportsSize(int size) { return size==5||size==6; }
}
