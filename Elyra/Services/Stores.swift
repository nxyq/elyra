import Foundation

final class LibraryStore: ObservableObject {
    @Published var files: [IPAFile] = []
    @Published var signed: [IPAFile] = []
    init() { reload() }
    func reload() {
        func list(_ d: URL) -> [IPAFile] {
            ((try? FileManager.default.contentsOfDirectory(at: d, includingPropertiesForKeys: nil)) ?? [])
                .filter { $0.pathExtension.lowercased() == "ipa" }.map { IPAFile(url: $0) }.sorted { $0.name < $1.name }
        }
        files = list(Store.ipas); signed = list(Store.signed)
    }
    func importIPA(_ url: URL) {
        let scoped = url.startAccessingSecurityScopedResource(); defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        let dest = Store.ipas.appendingPathComponent(url.lastPathComponent)
        try? FileManager.default.removeItem(at: dest)
        try? FileManager.default.copyItem(at: url, to: dest); reload()
    }
    func delete(_ f: IPAFile) { try? FileManager.default.removeItem(at: f.url); reload() }
    func download(_ app: SourceApp) async throws {
        let (tmp, _) = try await URLSession.shared.download(from: app.downloadURL)
        let dest = Store.ipas.appendingPathComponent("\(app.name)-\(app.version).ipa")
        try? FileManager.default.removeItem(at: dest)
        try FileManager.default.moveItem(at: tmp, to: dest)
        await MainActor.run { reload() }
    }
}

final class SourcesStore: ObservableObject {
    @Published var repos: [SourceRepo] = []
    @Published var apps: [UUID: [SourceApp]] = [:]
    private var url: URL { Store.base.appendingPathComponent("sources.json") }
    init() {
        if let d = try? Data(contentsOf: url) { repos = (try? JSONDecoder().decode([SourceRepo].self, from: d)) ?? [] }
    }
    func save() { try? JSONEncoder().encode(repos).write(to: url) }

    func add(_ s: String) async throws {
        guard let u = URL(string: s.trimmingCharacters(in: .whitespaces)) else { throw URLError(.badURL) }
        let (name, list) = try await fetch(u)
        let r = SourceRepo(url: u, name: name)
        await MainActor.run { repos.append(r); apps[r.id] = list; save() }
    }
    func refresh(_ r: SourceRepo) async {
        if let (_, list) = try? await fetch(r.url) { await MainActor.run { apps[r.id] = list } }
    }
    func remove(_ r: SourceRepo) { repos.removeAll { $0.id == r.id }; apps[r.id] = nil; save() }

    /// Supports AltStore / Feather-style repos (v1 flat and v2 `versions` array).
    private func fetch(_ u: URL) async throws -> (String, [SourceApp]) {
        let (d, _) = try await URLSession.shared.data(from: u)
        guard let j = try JSONSerialization.jsonObject(with: d) as? [String: Any] else { throw URLError(.cannotParseResponse) }
        let list: [SourceApp] = (j["apps"] as? [[String: Any]] ?? []).compactMap { a in
            var ver = a["version"] as? String, dl = a["downloadURL"] as? String
            if let v0 = (a["versions"] as? [[String: Any]])?.first { ver = ver ?? v0["version"] as? String; dl = dl ?? v0["downloadURL"] as? String }
            guard let name = a["name"] as? String, let bid = a["bundleIdentifier"] as? String,
                  let dls = dl, let du = URL(string: dls) else { return nil }
            return SourceApp(name: name, bundleID: bid, version: ver ?? "1.0", subtitle: a["subtitle"] as? String,
                             iconURL: (a["iconURL"] as? String).flatMap(URL.init), downloadURL: du)
        }
        return (j["name"] as? String ?? u.host ?? "Source", list)
    }
}
