import Foundation
import ZIPFoundation

struct SignOptions {
    var bundleID: String?
    var displayName: String?
    var version: String?
    var compressOutput: Bool = true
}

enum Signer {
    /// Unzip -> patch Info.plist -> sign with zsign -> package the signed app as an IPA.
    static func sign(ipa: URL, cert: SignCert, store: CertificateStore, options: SignOptions,
                     progress: @escaping (String) -> Void) async throws -> URL {
        let fm = FileManager.default
        let work = fm.temporaryDirectory.appendingPathComponent("elyra-\(UUID().uuidString)")
        try fm.createDirectory(at: work, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: work) }

        progress("Extracting IPA…")
        try fm.unzipItem(at: ipa, to: work)
        let payload = work.appendingPathComponent("Payload")
        guard let app = try fm.contentsOfDirectory(at: payload, includingPropertiesForKeys: nil).first(where: { $0.pathExtension == "app" })
        else { throw err("No .app found in Payload") }

        progress("Patching Info.plist…")
        let infoURL = app.appendingPathComponent("Info.plist")
        var info = (try PropertyListSerialization.propertyList(from: Data(contentsOf: infoURL), format: nil) as? [String: Any]) ?? [:]
        if let n = options.displayName, !n.isEmpty { info["CFBundleDisplayName"] = n; info["CFBundleName"] = n }
        if let v = options.version, !v.isEmpty { info["CFBundleShortVersionString"] = v }
        if let b = options.bundleID, !b.isEmpty { info["CFBundleIdentifier"] = b }
        try PropertyListSerialization.data(fromPropertyList: info, format: .binary, options: 0).write(to: infoURL)

        progress("Signing…")
        let bid = (info["CFBundleIdentifier"] as? String) ?? ""
        try ZsignBridge.signApp(atPath: app.path, p12: store.p12(cert).path, prov: store.prov(cert).path,
                                password: store.password(cert), bundleID: bid)

        progress(options.compressOutput ? "Compressing signed IPA…" : "Packaging signed IPA…")
        let displayName = (info["CFBundleDisplayName"] as? String ?? app.deletingPathExtension().lastPathComponent)
        let safeName = displayName.replacingOccurrences(of: "/", with: "-")
        let out = Store.signed.appendingPathComponent("\(safeName)-signed.ipa")
        try? fm.removeItem(at: out)
        try fm.zipItem(at: payload, to: out, shouldKeepParent: true,
                       compressionMethod: options.compressOutput ? .deflate : .none)
        return out
    }

    private static func err(_ m: String) -> NSError {
        NSError(domain: "Elyra", code: 3, userInfo: [NSLocalizedDescriptionKey: m])
    }
}
