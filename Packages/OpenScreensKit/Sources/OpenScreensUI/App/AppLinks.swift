import Foundation

/// Where the app points people for more.
public enum AppLinks {
    public static let website = URL(string: "https://www.szdanchen.cn/")!
    public static let support = URL(string: "https://www.szdanchen.cn/support/#homeport")!
    public static let privacy = URL(string: "https://www.szdanchen.cn/privacy/#homeport")!
    public static let issues = support
    public static let documentation = support
    public static let releases = website
    /// The newest release, for downloading by hand.
    public static let latestRelease = website
    /// Upstream OpenScreens source repository (MIT License compliance).
    public static let repository = URL(string: "https://github.com/burakgon/OpenScreens")!
    /// Where Tailscale access tokens and OAuth clients are created.
    public static let tailscaleKeys = URL(string: "https://login.tailscale.com/admin/settings/keys")!
}
