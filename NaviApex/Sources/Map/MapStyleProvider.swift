import Foundation

enum MapStyleProvider {
    // Development style only. Before public release, select a tile/style provider
    // with documented production terms, quotas, attribution and offline policy.
    static let developmentStyleURL = URL(
        string: "https://tiles.openfreemap.org/styles/liberty"
    )!
}
