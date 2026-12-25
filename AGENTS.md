# HomePort (OpenScreens) Guidelines

HomePort 是基于 Swift / SwiftPM 与 XcodeGen 的跨端（iOS / macOS）远程桌面客户端。

## 架构概览

- `Apps/Shared/`：跨平台 UI 与 AppIntents 入口
- `Apps/iOS/` & `Apps/macOS/`：平台 `Info.plist`、本地化与入口配置
- `Packages/OpenScreensKit/`：核心网络、发现、SSH 与远控逻辑（SwiftPM）
- `Config/Base.xcconfig` & `project.yml`：构建配置与工程生成源

## 工程与构建规范

- **XcodeGen 单一信源**：修改 target、entitlements、本地化或构建配置时，优先改 `project.yml` 与 `Config/Base.xcconfig` 并运行 `xcodegen generate`，避免只手改 `OpenScreens.xcodeproj/project.pbxproj`；`Signing.xcconfig` 与 `.p8` 密钥保持 gitignored。
- **避免 `xcodebuild` 卡死**：执行 `xcodebuild -list` 或 `-showBuildSettings` 时，携带 `-clonedSourcePackagesDirPath <dir> -disableAutomaticPackageResolution`（并确保 `Package.resolved` 受控），避免在 `Resolve Package Graph` 阶段联网挂起。
- **签名与上传**：`ExportOptions*.plist` 与 `scripts/release-ios.sh` 的 `signingStyle` 必须与 `project.yml` 一致（如 `manual` + `HomePort CI Store`），并采用 `destination: export` + `xcrun altool --upload-app` 无头上传（详见 `.agents/rules/ios-release-hygiene.md`）。
- **品牌与合规检查**：发布前确认 `Info.plist` 权限文案不出现未展开的 `$(DEVELOPMENT_LANGUAGE)`、不残留上游 `burakgon/OpenScreens` 链接，联系邮箱与隐私/支持页统一指向 `support@szdanchen.cn` 与 `https://www.szdanchen.cn/`。
