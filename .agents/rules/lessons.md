# Harness² Lessons

## Headless ASC Upload & Signing Style Consistency

- **Scope**: `invariant`
- **Target component**: `.agents/rules/ios-release-hygiene.md`
- **Observed failure (baseline)**: `ExportOptions.homeport.plist` and `scripts/release-ios.sh` used `destination: upload` + `signingStyle: automatic`, conflicting with `project.yml` `Manual` signing (`HomePort CI Store`) and failing headless auth.
- **Edit applied**: Require `destination: export` + `xcrun altool --apiKey/--apiIssuer` and `signingStyle` parity with `project.yml`.
- **Behavioral contrast (probe vs. baseline)**: Both probes immediately flagged the `Manual` vs `automatic` signing conflict and `$(DEVELOPMENT_LANGUAGE)` `Info.plist` expansion bug before wasting an archive run.
- **Decision**: `keep`
- **Apply when / Avoid when**: Apply to all iOS/macOS release scripts and `ExportOptions*.plist` edits; avoid when running local Debug simulator builds.

## XcodeGen Single Source of Truth & `Package.resolved` Hygiene

- **Scope**: `domain:xcodegen`
- **Target component**: `AGENTS.md`
- **Observed failure (baseline)**: `xcodebuild -list` stalled on `Resolve Package Graph` due to missing checked-in `Package.resolved`, and `OpenScreens.xcodeproj/project.pbxproj` had 37+ dirty files alongside `project.yml`.
- **Edit applied**: Documented `project.yml` + `Config/Base.xcconfig` as source of truth (`xcodegen generate`) and `-clonedSourcePackagesDirPath ... -disableAutomaticPackageResolution` for non-hanging `xcodebuild` queries.
- **Behavioral contrast (probe vs. baseline)**: Probe B's `xcodegen generate` test succeeded (`exit 0`) and isolated `Signing.xcconfig` masking `com.burakgon.openscreens` in `Base.xcconfig`.
- **Decision**: `keep`
- **Apply when / Avoid when**: Apply whenever modifying targets, entitlements, or build settings in `OpenScreens`; skip for pure Swift source edits inside `Packages/OpenScreensKit`.
