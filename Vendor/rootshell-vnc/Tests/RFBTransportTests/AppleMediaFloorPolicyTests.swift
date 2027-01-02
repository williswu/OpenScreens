import Testing
@testable import RFBTransport

@Suite("Apple media WAN High Performance floor policy")
struct AppleMediaFloorPolicyTests {

    @Test("Default policy treats cellular or sub-20 Mbps as below floor")
    func defaultFloorPolicy() {
        #expect(TransportSession.isAppleMediaPathBelowFloor(
            isCellular: true, estimateBps: 0, relaxed: false) == true)
        #expect(TransportSession.isAppleMediaPathBelowFloor(
            isCellular: true, estimateBps: 80_000_000, relaxed: false) == true)
        #expect(TransportSession.isAppleMediaPathBelowFloor(
            isCellular: false, estimateBps: 15_000_000, relaxed: false) == true)
        #expect(TransportSession.isAppleMediaPathBelowFloor(
            isCellular: false, estimateBps: 25_000_000, relaxed: false) == false)
        #expect(TransportSession.isAppleMediaPathBelowFloor(
            isCellular: false, estimateBps: 0, relaxed: false) == false)
    }

    @Test("Relaxed WAN policy allows cellular and relaxes floor to 5 Mbps")
    func relaxedWANFloorPolicy() {
        #expect(TransportSession.isAppleMediaPathBelowFloor(
            isCellular: true, estimateBps: 0, relaxed: true) == false)
        #expect(TransportSession.isAppleMediaPathBelowFloor(
            isCellular: true, estimateBps: 12_000_000, relaxed: true) == false)
        #expect(TransportSession.isAppleMediaPathBelowFloor(
            isCellular: true, estimateBps: 6_000_000, relaxed: true) == false)
        #expect(TransportSession.isAppleMediaPathBelowFloor(
            isCellular: true, estimateBps: 3_000_000, relaxed: true) == true)
        #expect(TransportSession.isAppleMediaPathBelowFloor(
            isCellular: false, estimateBps: 4_000_000, relaxed: true) == true)
    }
}
