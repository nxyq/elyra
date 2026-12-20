import Foundation

struct SignCert: Identifiable, Codable, Hashable {
    var id = UUID()
    var name: String
    var team: String
    var expiry: Date?
    var isExpired: Bool { (expiry ?? .distantFuture) < Date() }
}

struct IPAFile: Identifiable, Hashable {
    var id: String { url.path }
    var url: URL
    var name: String { url.deletingPathExtension().lastPathComponent }
    var size: Int64 { (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize).map(Int64.init) ?? 0 }
}

struct SourceRepo: Identifiable, Codable, Hashable {
    var id = UUID()
    var url: URL
    var name: String
}

struct SourceApp: Identifiable, Hashable {
    var id: String { bundleID + version }
    var name, bundleID, version: String
    var subtitle: String?
    var iconURL: URL?
    var downloadURL: URL
}

enum Store {
    static var base: URL {
        let u = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: u, withIntermediateDirectories: true); return u
    }
    static var docs: URL { FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0] }
    static var ipas: URL { let u = docs.appendingPathComponent("IPAs"); try? FileManager.default.createDirectory(at: u, withIntermediateDirectories: true); return u }
    static var signed: URL { let u = docs.appendingPathComponent("Signed"); try? FileManager.default.createDirectory(at: u, withIntermediateDirectories: true); return u }
}
