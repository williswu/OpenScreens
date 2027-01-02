import CoreGraphics
import Foundation
import Testing
@testable import OpenScreensCore

@Suite("Mac display resolution sync & WAN settings")
struct MacDisplayResolutionSyncTests {

    @Test("ConnectionSettings defaults and backwards-compatible decoding")
    func connectionSettingsDefaultsAndCodable() throws {
        let defaults = ConnectionSettings()
        #expect(defaults.preferHighPerformanceOverWAN == false)
        #expect(defaults.syncMacDisplayResolutionViaSSH == false)

        // Legacy JSON missing the new keys decodes cleanly with false defaults.
        let legacyJSON = Data(#"{"quality":"highPerformance","resolution":"matchWindow"}"#.utf8)
        let decodedLegacy = try JSONDecoder().decode(ConnectionSettings.self, from: legacyJSON)
        #expect(decodedLegacy.preferHighPerformanceOverWAN == false)
        #expect(decodedLegacy.syncMacDisplayResolutionViaSSH == false)

        // Round-trip when enabled.
        var enabled = ConnectionSettings()
        enabled.preferHighPerformanceOverWAN = true
        enabled.syncMacDisplayResolutionViaSSH = true
        let data = try JSONEncoder().encode(enabled)
        let roundTripped = try JSONDecoder().decode(ConnectionSettings.self, from: data)
        #expect(roundTripped.preferHighPerformanceOverWAN == true)
        #expect(roundTripped.syncMacDisplayResolutionViaSSH == true)
    }

    @Test("Parses displayplacer list output with multiple displays")
    func parseDisplayPlacerList() {
        let sample = """
        Persistent screen id: 37D8832A-2D66-02CA-B9F7-8F30A301B230
        Type: Mac built in screen
        Resolution: 1920x1080
        Hertz: 60
        Color Depth: 8
        Scaling: on
        Origin: (0,0) - main display
        Rotation: 0
        Enabled: true
        Resolutions for rotation 0:
          mode 0: res:1920x1080 hz:60 color_depth:8 scaling:on
          mode 1: res:1440x1080 hz:60 color_depth:8 scaling:on
          mode 2: res:1440x1008 hz:60 color_depth:8 scaling:on
          mode 3: res:1440x1008 hz:60 color_depth:8

        Persistent screen id: 11112222-3333-4444-5555-666677778888
        Type: 27 inch external screen
        Resolution: 2560x1440
        Origin: (1920,0)
        Resolutions for rotation 0:
          mode 0: res:2560x1440 hz:60 color_depth:8 scaling:on

        Execute the command below to set your screens to the current arrangement:

        displayplacer "id:37D8832A-2D66-02CA-B9F7-8F30A301B230 res:1920x1080 hz:60 color_depth:8 enabled:true scaling:on origin:(0,0) degree:0" "id:11112222-3333-4444-5555-666677778888 res:2560x1440 hz:60 color_depth:8 enabled:true scaling:on origin:(1920,0) degree:0"
        """

        let snapshot = MacDisplayResolutionSync.parseDisplayPlacerList(sample)
        #expect(snapshot != nil)
        #expect(snapshot?.primaryDisplayID == "37D8832A-2D66-02CA-B9F7-8F30A301B230")
        #expect(snapshot?.currentWidth == 1920)
        #expect(snapshot?.currentHeight == 1080)
        #expect(snapshot?.primaryModes.count == 4)
        #expect(snapshot?.restoreSpecs.count == 2)
    }

    @Test("Returns nil when displayplacer is missing")
    func missingDisplayPlacerReturnsNil() {
        #expect(MacDisplayResolutionSync.parseDisplayPlacerList(MacDisplayResolutionSync.missingToolMarker) == nil)
    }

    @Test("Selects closest aspect ratio HiDPI mode for iPad")
    func selectBestModeForIPad() {
        let modes: [MacDisplayResolutionSync.DisplayMode] = [
            .init(width: 1920, height: 1080, hz: 60, colorDepth: 8, scalingOn: true), // 1.778
            .init(width: 1440, height: 1080, hz: 60, colorDepth: 8, scalingOn: true), // 1.333
            .init(width: 1440, height: 1008, hz: 60, colorDepth: 8, scalingOn: false), // 1.429 non-HiDPI
            .init(width: 1440, height: 1008, hz: 60, colorDepth: 8, scalingOn: true),  // 1.429 HiDPI
        ]

        // iPad Pro 11" logical viewport ~1194x834 (1.432 aspect ratio)
        let best = MacDisplayResolutionSync.selectBestMode(
            for: CGSize(width: 1194, height: 834),
            preferHiDPI: true,
            from: modes)
        #expect(best == MacDisplayResolutionSync.DisplayMode(
            width: 1440, height: 1008, hz: 60, colorDepth: 8, scalingOn: true))
    }

    @Test("Builds safe apply and restore commands and rejects injection")
    func applyAndRestoreCommands() {
        let snapshot = MacDisplayResolutionSync.Snapshot(
            primaryDisplayID: "37D8832A-2D66-02CA-B9F7-8F30A301B230",
            currentWidth: 1920,
            currentHeight: 1080,
            primaryModes: [],
            restoreSpecs: [
                "id:37D8832A-2D66-02CA-B9F7-8F30A301B230 res:1920x1080 hz:60 color_depth:8 enabled:true scaling:on origin:(0,0) degree:0",
                "id:SECOND-DISPLAY res:2560x1440 hz:60 color_depth:8 enabled:true scaling:on origin:(1920,0) degree:0",
            ])
        let mode = MacDisplayResolutionSync.DisplayMode(
            width: 1440, height: 1008, hz: 60, colorDepth: 8, scalingOn: true)

        let applyCmd = MacDisplayResolutionSync.applyCommand(snapshot: snapshot, mode: mode)
        #expect(applyCmd?.contains("res:1440x1008") == true)
        #expect(applyCmd?.contains("id:SECOND-DISPLAY") == true)

        let restoreCmd = MacDisplayResolutionSync.restoreCommand(snapshot: snapshot)
        #expect(restoreCmd?.contains("res:1920x1080") == true)
        #expect(restoreCmd?.contains("id:SECOND-DISPLAY") == true)

        // Malicious display ID or spec must be rejected.
        let unsafeSnapshot = MacDisplayResolutionSync.Snapshot(
            primaryDisplayID: "abc;rm -rf /",
            currentWidth: 1920,
            currentHeight: 1080,
            primaryModes: [],
            restoreSpecs: ["id:abc;rm -rf /"])
        #expect(MacDisplayResolutionSync.applyCommand(snapshot: unsafeSnapshot, mode: mode) == nil)
        #expect(MacDisplayResolutionSync.restoreCommand(snapshot: unsafeSnapshot) == nil)
    }
}
