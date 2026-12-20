import SwiftUI

struct LibraryView: View {
    @EnvironmentObject var lib: LibraryStore
    @State private var importing = false
    @State private var selected: IPAFile?
    @State private var shareURL: URL?

    var body: some View {
        NavigationStack {
            ZStack {
                ElyraBackground()
                ScrollView {
                    LazyVStack(spacing: 12) {
                        header("IPAs")
                        ForEach(lib.files) { f in
                            row(f).onTapGesture { selected = f }
                                .contextMenu { Button("Delete", role: .destructive) { lib.delete(f) } }
                        }
                        if lib.files.isEmpty { Text("Import an IPA or download one from Sources.").foregroundStyle(.secondary).padding() }
                        header("Signed")
                        ForEach(lib.signed) { f in
                            row(f).onTapGesture { shareURL = f.url }
                                .contextMenu { Button("Delete", role: .destructive) { lib.delete(f) } }
                        }
                    }.padding()
                }
            }
            .navigationTitle("Elyra")
            .toolbar { Button { importing = true } label: { Image(systemName: "plus") } }
            .fileImporter(isPresented: $importing, allowedContentTypes: [.item], allowsMultipleSelection: true) {
                if case .success(let urls) = $0 { urls.filter { $0.pathExtension.lowercased() == "ipa" }.forEach(lib.importIPA) }
            }
            .sheet(item: $selected) { SignSheet(ipa: $0) }
            .sheet(item: Binding(get: { shareURL.map(ShareItem.init) }, set: { _ in shareURL = nil })) { ShareSheet(url: $0.url) }
        }
    }
    func header(_ t: String) -> some View { Text(t).font(.title3.bold()).frame(maxWidth: .infinity, alignment: .leading) }
    func row(_ f: IPAFile) -> some View {
        HStack {
            Image(systemName: "app.gift.fill").font(.title2).foregroundStyle(Theme.flare)
            VStack(alignment: .leading) { Text(f.name).font(.headline); Text(ByteCountFormatter.string(fromByteCount: f.size, countStyle: .file)).font(.caption).foregroundStyle(.secondary) }
            Spacer(); Image(systemName: "chevron.right").foregroundStyle(.secondary)
        }.padding().glassCard()
    }
}

struct ShareItem: Identifiable { let url: URL; var id: URL { url } }
struct ShareSheet: UIViewControllerRepresentable {
    let url: URL
    func makeUIViewController(context: Context) -> UIActivityViewController { UIActivityViewController(activityItems: [url], applicationActivities: nil) }
    func updateUIViewController(_ c: UIActivityViewController, context: Context) {}
}

struct SignSheet: View {
    let ipa: IPAFile
    @EnvironmentObject var certs: CertificateStore
    @EnvironmentObject var lib: LibraryStore
    @Environment(\.dismiss) var dismiss
    @State private var certID: UUID?
    @State private var bundleID = ""
    @State private var name = ""
    @State private var version = ""
    @State private var status = ""
    @State private var busy = false
    @State private var result: URL?
    @State private var error: String?

    var body: some View {
        NavigationStack {
            Form {
                Section("Certificate") {
                    Picker("Certificate", selection: $certID) {
                        Text("Select…").tag(UUID?.none)
                        ForEach(certs.certs) { Text($0.name + ($0.isExpired ? " (expired)" : "")).tag(Optional($0.id)) }
                    }
                }
                Section("Modify (optional)") {
                    TextField("Bundle ID", text: $bundleID).textInputAutocapitalization(.never).autocorrectionDisabled()
                    TextField("Display name", text: $name)
                    TextField("Version", text: $version)
                }
                if busy { Section { HStack { ProgressView(); Text(status) } } }
                if let error { Section { Text(error).foregroundStyle(.red) } }
                if let result { Section { Button("Export signed IPA", systemImage: "square.and.arrow.up") { share = result } } }
                Section { Button("Sign") { Task { await run() } }.disabled(certID == nil || busy) }
            }
            .navigationTitle(ipa.name).navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Done") { dismiss() } }
            .sheet(item: Binding(get: { share.map(ShareItem.init) }, set: { _ in share = nil })) { ShareSheet(url: $0.url) }
        }
    }
    @State private var share: URL?
    func run() async {
        guard let c = certs.certs.first(where: { $0.id == certID }) else { return }
        busy = true; error = nil; result = nil
        do {
            let out = try await Signer.sign(ipa: ipa.url, cert: c, store: certs,
                options: .init(bundleID: bundleID, displayName: name, version: version)) { s in Task { @MainActor in status = s } }
            result = out; lib.reload()
        } catch { self.error = error.localizedDescription }
        busy = false
    }
}
