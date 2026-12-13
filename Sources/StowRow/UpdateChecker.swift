import Foundation
import StowRowCore
import SwiftUI

@MainActor
final class UpdateChecker: ObservableObject {
    enum Status {
        case idle, checking, upToDate, failed
    }

    @Published private(set) var status = Status.idle
    @Published private(set) var available: ReleaseUpdate?

    let installedVersion: ReleaseVersion?

    init(installedVersion: ReleaseVersion? = (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String)
        .flatMap({ ReleaseVersion($0) })) {
        self.installedVersion = installedVersion
    }

    private var nextAutomaticCheck = Date.distantPast
    private let ignoredKey = "ignoredUpdate"

    func ignore() {
        guard let available else { return }
        UserDefaults.standard.set(available.version.description, forKey: ignoredKey)
        self.available = nil
    }

    func check(manually: Bool = false, refreshBadge: @escaping () -> Void) {
        let started = Date()
        guard let installedVersion, status != .checking, manually || started >= nextAutomaticCheck else { return }
        status = .checking
        Task {
            do {
                let update = try await Self.fetchUpdate(after: installedVersion)
                let ignored = UserDefaults.standard.string(forKey: ignoredKey)
                available = manually || update?.version.description != ignored ? update : nil
                nextAutomaticCheck = started.addingTimeInterval(24 * 60 * 60)
                status = manually && update == nil ? .upToDate : .idle
                refreshBadge()
            } catch {
                nextAutomaticCheck = Date().addingTimeInterval(60 * 60)
                status = manually ? .failed : .idle
            }
        }
    }

    private static func fetchUpdate(after installedVersion: ReleaseVersion) async throws -> ReleaseUpdate? {
        let manifest = URL(string: "https://jambo2018.github.io/stow-row/update.json")!
        let request = URLRequest(url: manifest, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 12)
        let (data, response) = try await URLSession.shared.data(for: request)
        if let http = response as? HTTPURLResponse, http.statusCode == 200 {
            return try ReleaseUpdate.published(in: data, after: installedVersion)
        }
        // During migration only: a Pages deployment without the manifest.
        guard (response as? HTTPURLResponse)?.statusCode == 404 else { throw URLError(.badServerResponse) }
        var page = 1
        var newest: ReleaseUpdate?
        // GitHub's latest-release endpoint omits prereleases.
        while true {
            let url = URL(string: "https://api.github.com/repos/Jambo2018/stow-row/releases?per_page=100&page=\(page)")!
            var request = URLRequest(url: url, timeoutInterval: 15)
            request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
            request.setValue("StowRow", forHTTPHeaderField: "User-Agent")
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let response = response as? HTTPURLResponse, response.statusCode == 200 else {
                throw URLError(.badServerResponse)
            }
            if let update = try ReleaseUpdate.newest(in: data, after: newest?.version ?? installedVersion) {
                newest = update
            }
            guard response.value(forHTTPHeaderField: "Link")?.contains("rel=\"next\"") == true else { return newest }
            page += 1
        }
    }
}
