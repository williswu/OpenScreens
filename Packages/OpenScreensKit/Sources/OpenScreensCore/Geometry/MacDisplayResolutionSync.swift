import CoreGraphics
import Foundation

/// Matches a remote Mac's physical or virtual display resolution to the local
/// client viewport over SSH using `displayplacer`, and restores the original
/// configuration when the session disconnects.
///
/// This bridges the gap when Apple Screen Sharing falls back to Standard mode
/// (such as over a TCP-only domain forward or SSH tunnel), where macOS does
/// not automatically synthesize a client-sized virtual display.
public enum MacDisplayResolutionSync {

    /// One available display mode advertised by `displayplacer list`.
    public struct DisplayMode: Equatable, Sendable {
        public let width: Int
        public let height: Int
        public let hz: Int?
        public let colorDepth: Int?
        public let scalingOn: Bool

        public init(width: Int, height: Int, hz: Int? = nil, colorDepth: Int? = nil, scalingOn: Bool = false) {
            self.width = width
            self.height = height
            self.hz = hz
            self.colorDepth = colorDepth
            self.scalingOn = scalingOn
        }

        public var aspectRatio: Double {
            guard height > 0 else { return 0 }
            return Double(width) / Double(height)
        }
    }

    /// Parsed state of a remote Mac's displays from `displayplacer list`.
    public struct Snapshot: Equatable, Sendable {
        /// Persistent screen ID of the main display (origin `(0,0)` or first).
        public let primaryDisplayID: String
        /// Current resolution of the primary display, if parsed.
        public let currentWidth: Int?
        public let currentHeight: Int?
        /// Available modes for the primary display.
        public let primaryModes: [DisplayMode]
        /// Sanitized argument specs from the trailing `displayplacer "..."` restore line.
        public let restoreSpecs: [String]

        public init(
            primaryDisplayID: String,
            currentWidth: Int?,
            currentHeight: Int?,
            primaryModes: [DisplayMode],
            restoreSpecs: [String]
        ) {
            self.primaryDisplayID = primaryDisplayID
            self.currentWidth = currentWidth
            self.currentHeight = currentHeight
            self.primaryModes = primaryModes
            self.restoreSpecs = restoreSpecs
        }
    }

    /// Safe command that locates `displayplacer` (including Apple Silicon and
    /// Intel Homebrew prefixes) and prints its current display list.
    public static let listDisplaysCommand =
        "PATH=\"/opt/homebrew/bin:/usr/local/bin:$PATH\"; "
        + "if command -v displayplacer >/dev/null 2>&1; then "
        + "displayplacer list; "
        + "else echo \"__OPENSCREENS_NO_DISPLAYPLACER__\"; fi"

    public static let missingToolMarker = "__OPENSCREENS_NO_DISPLAYPLACER__"

    /// Parses the output of `displayplacer list`.
    public static func parseDisplayPlacerList(_ output: String) -> Snapshot? {
        guard !output.contains(missingToolMarker) else { return nil }

        let lines = output
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        guard let restoreLine = lines.last(where: { $0.hasPrefix("displayplacer ") }) else {
            return nil
        }
        let restoreSpecs = extractQuotedSpecs(from: restoreLine)
        guard !restoreSpecs.isEmpty else { return nil }

        // Split into per-display sections by "Persistent screen id:".
        struct RawDisplay {
            var id: String
            var isPrimary: Bool = false
            var currentWidth: Int?
            var currentHeight: Int?
            var modes: [DisplayMode] = []
        }

        var displays: [RawDisplay] = []
        for line in lines {
            if line.hasPrefix("Persistent screen id:") {
                let id = line
                    .dropFirst("Persistent screen id:".count)
                    .trimmingCharacters(in: .whitespaces)
                if isSafeToken(id) {
                    displays.append(RawDisplay(id: id))
                }
                continue
            }
            guard !displays.isEmpty else { continue }
            let idx = displays.count - 1

            if line.hasPrefix("Origin:") && line.contains("(0,0)") {
                displays[idx].isPrimary = true
            } else if line.hasPrefix("Resolution:") {
                let raw = line.dropFirst("Resolution:".count).trimmingCharacters(in: .whitespaces)
                if let (w, h) = parseResolutionPair(raw) {
                    displays[idx].currentWidth = w
                    displays[idx].currentHeight = h
                }
            } else if line.hasPrefix("mode ") {
                if let mode = parseModeLine(line) {
                    displays[idx].modes.append(mode)
                }
            }
        }

        guard let primary = displays.first(where: { $0.isPrimary }) ?? displays.first else {
            return nil
        }

        return Snapshot(
            primaryDisplayID: primary.id,
            currentWidth: primary.currentWidth,
            currentHeight: primary.currentHeight,
            primaryModes: primary.modes,
            restoreSpecs: restoreSpecs)
    }

    /// Selects the available display mode whose aspect ratio and size best
    /// match `targetSize` (in logical points), minimizing black bars on the
    /// client screen.
    public static func selectBestMode(
        for targetSize: CGSize,
        preferHiDPI: Bool = true,
        from modes: [DisplayMode]
    ) -> DisplayMode? {
        guard targetSize.width > 1, targetSize.height > 1, !modes.isEmpty else { return nil }
        let targetAspect = Double(targetSize.width / targetSize.height)
        let targetWidth = Double(targetSize.width)

        // Filter out tiny unusable modes when larger ones exist.
        let usable = modes.filter { $0.width >= 800 && $0.height >= 600 }
        let pool = usable.isEmpty ? modes : usable

        return pool.min { lhs, rhs in
            score(lhs, targetAspect: targetAspect, targetWidth: targetWidth, preferHiDPI: preferHiDPI)
                < score(rhs, targetAspect: targetAspect, targetWidth: targetWidth, preferHiDPI: preferHiDPI)
        }
    }

    private static func score(
        _ mode: DisplayMode,
        targetAspect: Double,
        targetWidth: Double,
        preferHiDPI: Bool
    ) -> Double {
        let aspectDiff = abs(mode.aspectRatio - targetAspect) / max(targetAspect, 0.1)
        let widthDiff = abs(Double(mode.width) - targetWidth) / max(targetWidth, 1.0)
        let hidpiPenalty = (preferHiDPI && !mode.scalingOn) ? 0.08 : 0.0
        let hzBonus = (mode.hz ?? 60) >= 60 ? 0.0 : 0.02
        // Aspect ratio match dominates so black bars are minimized.
        return aspectDiff * 10.0 + widthDiff * 0.5 + hidpiPenalty + hzBonus
    }

    /// Builds a shell-safe `displayplacer` command to switch the primary
    /// display to `mode`, preserving the remaining displays from `snapshot`.
    public static func applyCommand(
        snapshot: Snapshot,
        mode: DisplayMode
    ) -> String? {
        guard isSafeToken(snapshot.primaryDisplayID) else { return nil }

        var parts = [
            "id:\(snapshot.primaryDisplayID)",
            "res:\(mode.width)x\(mode.height)",
        ]
        if let hz = mode.hz, hz > 0 {
            parts.append("hz:\(hz)")
        }
        if let depth = mode.colorDepth, depth > 0 {
            parts.append("color_depth:\(depth)")
        }
        parts.append("scaling:\(mode.scalingOn ? "on" : "off")")
        parts.append("origin:(0,0)")
        parts.append("degree:0")

        let primarySpec = parts.joined(separator: " ")
        guard isSafeSpec(primarySpec) else { return nil }

        // Keep any secondary display specs intact so multi-display setups don't shift.
        let otherSpecs = snapshot.restoreSpecs.filter {
            !$0.contains("id:\(snapshot.primaryDisplayID)")
        }
        let allSpecs = [primarySpec] + otherSpecs
        return buildDisplayPlacerCommand(specs: allSpecs)
    }

    /// Builds a shell-safe `displayplacer` command to restore the exact
    /// display configuration captured before connecting.
    public static func restoreCommand(snapshot: Snapshot) -> String? {
        buildDisplayPlacerCommand(specs: snapshot.restoreSpecs)
    }

    private static func buildDisplayPlacerCommand(specs: [String]) -> String? {
        guard !specs.isEmpty, specs.allSatisfy(isSafeSpec) else { return nil }
        let quoted = specs.map { "'\($0)'" }.joined(separator: " ")
        return "PATH=\"/opt/homebrew/bin:/usr/local/bin:$PATH\" displayplacer \(quoted)"
    }

    // MARK: - Parsing helpers

    private static func extractQuotedSpecs(from line: String) -> [String] {
        var specs: [String] = []
        var current = ""
        var inQuotes = false
        for ch in line {
            if ch == "\"" {
                if inQuotes {
                    let trimmed = current.trimmingCharacters(in: .whitespaces)
                    if !trimmed.isEmpty, isSafeSpec(trimmed) {
                        specs.append(trimmed)
                    }
                    current = ""
                }
                inQuotes.toggle()
            } else if inQuotes {
                current.append(ch)
            }
        }
        return specs
    }

    private static func parseModeLine(_ line: String) -> DisplayMode? {
        // Example: "mode 42: res:1680x1050 hz:60 color_depth:8 scaling:on"
        let tokens = line.split(whereSeparator: { $0.isWhitespace })
        var width: Int?
        var height: Int?
        var hz: Int?
        var colorDepth: Int?
        var scalingOn = false

        for token in tokens {
            if token.hasPrefix("res:") {
                let raw = String(token.dropFirst(4))
                if let (w, h) = parseResolutionPair(raw) {
                    width = w
                    height = h
                }
            } else if token.hasPrefix("hz:") {
                hz = Int(token.dropFirst(3))
            } else if token.hasPrefix("color_depth:") {
                colorDepth = Int(token.dropFirst(12))
            } else if token == "scaling:on" {
                scalingOn = true
            }
        }

        guard let w = width, let h = height, w > 0, h > 0 else { return nil }
        return DisplayMode(width: w, height: h, hz: hz, colorDepth: colorDepth, scalingOn: scalingOn)
    }

    private static func parseResolutionPair(_ raw: String) -> (Int, Int)? {
        let parts = raw.split(separator: "x")
        guard parts.count == 2,
              let w = Int(parts[0]),
              let h = Int(parts[1]),
              w > 0, h > 0 else { return nil }
        return (w, h)
    }

    private static func isSafeToken(_ token: String) -> Bool {
        !token.isEmpty && token.unicodeScalars.allSatisfy { scalar in
            CharacterSet.alphanumerics.contains(scalar) || scalar == "-" || scalar == "_"
        }
    }

    private static func isSafeSpec(_ spec: String) -> Bool {
        !spec.isEmpty && spec.unicodeScalars.allSatisfy { scalar in
            CharacterSet.alphanumerics.contains(scalar)
                || " :._(),+-".unicodeScalars.contains(scalar)
        }
    }
}
