import Foundation
import UIKit
import Vapor
import NIOSSL
import ZIPFoundation

/// Hosts an already-signed IPA on the device and asks iOS to install it using
/// the standard itms-services manifest flow.
@MainActor
final class OTAInstaller: ObservableObject {
    @Published private(set) var status = "Ready"
    private var application: Application?

    private struct ServerPack: Decodable {
        struct Info: Decodable {
            struct Domains: Decodable { let commonName: String }
            let domains: Domains
        }
        let cert: String
        let key1: String
        let key2: String
        let info: Info
        var privateKey: String { key1 + key2 }
    }

    func install(_ ipa: URL) async throws {
        guard FileManager.default.fileExists(atPath: ipa.path) else {
            throw failure("The signed IPA could not be found.")
        }
        status = "Preparing secure install server…"
        let pack = try await loadServerPack()
        let commonName = pack.info.domains.commonName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !commonName.isEmpty,
              let hostURL = URL(string: "https://\(commonName)") else {
            throw failure("The installation certificate pack has an invalid host name.")
        }

        let work = FileManager.default.temporaryDirectory.appendingPathComponent("elyra-ota-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: work, withIntermediateDirectories: true)
        let certURL = work.appendingPathComponent("server.crt")
        let keyURL = work.appendingPathComponent("server.pem")
        try Data(pack.cert.utf8).write(to: certURL)
        try Data(pack.privateKey.utf8).write(to: keyURL)

        let certificateChain = try NIOSSLCertificate.fromPEMFile(certURL.path).map {
            NIOSSLCertificateSource.certificate($0)
        }
        let privateKey = try NIOSSLPrivateKey(file: keyURL.path, format: .pem)
        let tls = TLSConfiguration.makeServerConfiguration(
            certificateChain: certificateChain,
            privateKey: .privateKey(privateKey)
        )

        let port = Int.random(in: 4100...8900)
        let token = UUID().uuidString.lowercased()
        let metadata = try readAppMetadata(from: ipa)
        let app = try await Application.make(.production)
        app.http.server.configuration.hostname = commonName
        app.http.server.configuration.address = .hostname("0.0.0.0", port: port)
        app.http.server.configuration.port = port
        app.http.server.configuration.tlsConfiguration = tls
        app.routes.defaultMaxBodySize = "2gb"

        let ipaPath = ipa.path
        let manifestPath = "/\(token).plist"
        let packagePath = "/\(token).ipa"
        let payloadURL = "https://\(commonName):\(port)\(packagePath)"
        let manifestURL = "https://\(commonName):\(port)\(manifestPath)"
        let manifest: [String: Any] = [
            "items": [[
                "assets": [["kind": "software-package", "url": payloadURL]],
                "metadata": [
                    "bundle-identifier": metadata.bundleID,
                    "bundle-version": metadata.version,
                    "kind": "software",
                    "title": metadata.name
                ]
            ]]
        ]
        let manifestData = try PropertyListSerialization.data(fromPropertyList: manifest, format: .xml, options: 0)

        app.get(manifestPath) { _ async throws -> Response in
            var headers = HTTPHeaders()
            headers.add(name: .contentType, value: "application/xml")
            return Response(status: .ok, headers: headers, body: .init(data: manifestData))
        }
        app.get(packagePath) { req async throws -> Response in
            req.fileio.streamFile(at: ipaPath)
        }

        do {
            try await app.start()
        } catch {
            try? await app.asyncShutdown()
            try? FileManager.default.removeItem(at: work)
            throw error
        }

        application = app
        status = "Opening iOS installer…"
        var components = URLComponents()
        components.scheme = "itms-services"
        components.queryItems = [
            URLQueryItem(name: "action", value: "download-manifest"),
            URLQueryItem(name: "url", value: manifestURL)
        ]
        guard let installURL = components.url else {
            throw failure("Could not create the iOS installation link.")
        }
        await UIApplication.shared.open(installURL)
        _ = hostURL
        status = "Install request sent to iOS"
    }

    func stop() async {
        guard let app = application else { return }
        application = nil
        try? await app.asyncShutdown()
        status = "Server stopped"
    }

    private func loadServerPack() async throws -> ServerPack {
        guard let url = URL(string: "https://backloop.dev/pack.json") else {
            throw failure("Invalid certificate service URL.")
        }
        let (data, response) = try await URLSession.shared.data(from: url)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else {
            throw failure("Could not download the HTTPS certificate pack.")
        }
        return try JSONDecoder().decode(ServerPack.self, from: data)
    }

    private func readAppMetadata(from ipa: URL) throws -> (bundleID: String, version: String, name: String) {
        guard let archive = Archive(url: ipa, accessMode: .read),
              let entry = archive.first(where: { $0.path.hasPrefix("Payload/") && $0.path.hasSuffix(".app/Info.plist") }) else {
            throw failure("The IPA does not contain an app Info.plist.")
        }
        var data = Data()
        _ = try archive.extract(entry) { data.append($0) }
        guard let info = try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
              let bundleID = info["CFBundleIdentifier"] as? String else {
            throw failure("Could not read the app's bundle identifier.")
        }
        let version = info["CFBundleShortVersionString"] as? String ?? "1.0"
        let name = info["CFBundleDisplayName"] as? String ?? info["CFBundleName"] as? String ?? "App"
        return (bundleID, version, name)
    }

    private func failure(_ message: String) -> NSError {
        NSError(domain: "Elyra.OTA", code: 1, userInfo: [NSLocalizedDescriptionKey: message])
    }
}
