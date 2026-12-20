import Foundation
import Security

final class CertificateStore: ObservableObject {
    @Published var certs: [SignCert] = []
    private var indexURL: URL { Store.base.appendingPathComponent("certs.json") }
    init() { load() }

    func dir(_ c: SignCert) -> URL { Store.base.appendingPathComponent("Certs/\(c.id.uuidString)") }
    func p12(_ c: SignCert) -> URL { dir(c).appendingPathComponent("cert.p12") }
    func prov(_ c: SignCert) -> URL { dir(c).appendingPathComponent("profile.mobileprovision") }

    func password(_ c: SignCert) -> String {
        let q: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrAccount as String: c.id.uuidString,
                                kSecReturnData as String: true]
        var out: AnyObject?
        guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess, let d = out as? Data else { return "" }
        return String(data: d, encoding: .utf8) ?? ""
    }
    private func savePassword(_ p: String, for c: SignCert) {
        let q: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrAccount as String: c.id.uuidString,
                                kSecValueData as String: Data(p.utf8)]
        SecItemAdd(q as CFDictionary, nil)
    }

    func add(name: String, p12Data: Data, provData: Data, password: String) throws {
        // Validate the p12 + password
        var items: CFArray?
        let st = SecPKCS12Import(p12Data as CFData, [kSecImportExportPassphrase as String: password] as CFDictionary, &items)
        guard st == errSecSuccess else { throw NSError(domain: "Elyra", code: 2, userInfo: [NSLocalizedDescriptionKey: "Wrong certificate password or invalid .p12"]) }
        let info = Self.parseProfile(provData)
        var c = SignCert(name: name.isEmpty ? (info.name ?? "Certificate") : name, team: info.team ?? "Unknown", expiry: info.expiry)
        c.id = UUID()
        try FileManager.default.createDirectory(at: dir(c), withIntermediateDirectories: true)
        try p12Data.write(to: p12(c)); try provData.write(to: prov(c))
        savePassword(password, for: c)
        certs.append(c); save()
    }

    func remove(_ c: SignCert) {
        try? FileManager.default.removeItem(at: dir(c))
        SecItemDelete([kSecClass as String: kSecClassGenericPassword, kSecAttrAccount as String: c.id.uuidString] as CFDictionary)
        certs.removeAll { $0.id == c.id }; save()
    }

    static func parseProfile(_ data: Data) -> (name: String?, team: String?, expiry: Date?) {
        guard let s = data.range(of: Data("<?xml".utf8)), let e = data.range(of: Data("</plist>".utf8)),
              let plist = try? PropertyListSerialization.propertyList(from: data[s.lowerBound..<e.upperBound], format: nil) as? [String: Any]
        else { return (nil, nil, nil) }
        return (plist["Name"] as? String, plist["TeamName"] as? String, plist["ExpirationDate"] as? Date)
    }

    private func load() {
        if let d = try? Data(contentsOf: indexURL) { certs = (try? JSONDecoder().decode([SignCert].self, from: d)) ?? [] }
    }
    private func save() { try? JSONEncoder().encode(certs).write(to: indexURL) }
}
