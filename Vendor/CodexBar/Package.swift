// swift-tools-version: 6.2
import PackageDescription
// QuotaClock packages only the upstream data layer and CLI, not the upstream app.
let package = Package(name: "CodexBar", defaultLocalization: "en", platforms: [.macOS(.v14)], products: [
    .executable(name: "CodexBarCLI", targets: ["CodexBarCLI"])
], dependencies: [
    .package(url: "https://github.com/steipete/Commander", from: "0.3.1"),
    .package(url: "https://github.com/apple/swift-crypto.git", from: "5.2.0"),
    .package(url: "https://github.com/apple/swift-log", from: "1.17.2"),
    .package(url: "https://github.com/steipete/SweetCookieKit", from: "0.6.0")
], targets: [
    .target(name: "CQuickJS", path: "Sources/CQuickJS", exclude: ["README.md", "LICENSE"], publicHeadersPath: "include", cSettings: [.define("_GNU_SOURCE")]),
    // Linux-only upstream dependency; declared so the CodexBarCore manifest edge resolves.
    .systemLibrary(name: "CSQLite3", path: "Sources/CSQLite3"),
    .target(name: "CodexBarCore", dependencies: ["CQuickJS", .target(name: "CSQLite3", condition: .when(platforms: [.linux])), .product(name: "Crypto", package: "swift-crypto"), .product(name: "Logging", package: "swift-log"), .product(name: "SweetCookieKit", package: "SweetCookieKit")], resources: [.process("Resources")], swiftSettings: [.enableUpcomingFeature("StrictConcurrency")], linkerSettings: [.linkedFramework("JavaScriptCore")]),
    .executableTarget(name: "CodexBarCLI", dependencies: ["CodexBarCore", .product(name: "Commander", package: "Commander"), .product(name: "Crypto", package: "swift-crypto")], swiftSettings: [.enableUpcomingFeature("StrictConcurrency")])
])
