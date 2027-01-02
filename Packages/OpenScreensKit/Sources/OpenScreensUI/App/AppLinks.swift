import Foundation

/// Where the app points people for more.
public enum AppLinks {
    public static let website = URL(string: "https://www.szdanchen.cn/")!
    public static let support = URL(string: "https://www.szdanchen.cn/support/#homeport")!
    public static let privacy = URL(string: "https://www.szdanchen.cn/privacy/#homeport")!
    public static let privacyPolicy = privacy
    public static let issues = support
    public static let documentation = support
    public static let releases = website
    /// The newest release, for downloading by hand.
    public static let latestRelease = website
    /// Upstream OpenScreens source repository (MIT License compliance).
    public static let repository = URL(string: "https://github.com/burakgon/OpenScreens")!
    /// Where the files of the upstream project live, for relative links.
    static let files = URL(string: "https://github.com/burakgon/OpenScreens/blob/main/")!
    /// The terms the app is used under when it comes from the App Store,
    /// which are Apple's own for every app that states no others.
    public static let termsOfUse = URL(
        string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!
    /// Where Tailscale access tokens and OAuth clients are created.
    public static let tailscaleKeys = URL(string: "https://login.tailscale.com/admin/settings/keys")!

    /// Who makes the app, as the name is written on GitHub, and where to
    /// follow what comes next. The read-me and the Linux app say the same.
    public static let developerName = "Burak Goncu"
    public static let developerOnGitHub = URL(string: "https://github.com/burakgon")!
    public static let developerOnX = URL(string: "https://x.com/bgnceo")!
    public static let developerOnLinkedIn = URL(
        string: "https://www.linkedin.com/in/burak-g%C3%B6nc%C3%BC-66a01086")!
}
