import SwiftUI
import UniformTypeIdentifiers

struct LibraryView: View {
    @EnvironmentObject var lib: LibraryStore
    @State private var importing = false
    @State private var signing: [IPAFile] = []
    @State private var shareURL: URL?
    @State private var query = ""
    @StateObject private var ota = OTAInstaller()
    @State private var installError: String?


    private var filteredFiles: [IPAFile] {
        lib.files.filter { query.isEmpty || $0.name.localizedCaseInsensitiveContains(query) }
    }
    private var filteredSigned: [IPAFile] {
        lib.signed.filter { query.isEmpty || $0.name.localizedCaseInsensitiveContains(query) }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                ElyraBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        hero
                        HStack(spacing: 10) {
                            stat("Imported", value: lib.files.count, icon: "square.stack.3d.up")
                            stat("Signed", value: lib.signed.count, icon: "checkmark.seal")
                        }
                        HStack {
                            sectionTitle("Your IPAs")
                            Spacer()
                            if !lib.files.isEmpty {
                                Button { signing = lib.files } label: {
                                    Label("Sign all", systemImage: "signature").font(.subheadline.weight(.semibold))
                                }.buttonStyle(.bordered).tint(.white)
                            }
                        }
                        if filteredFiles.isEmpty {
                            emptyState(icon: "tray", title: "No imported IPAs", subtitle: "Import one or more IPA files, or share them to Elyra from Files and other apps.")
                        } else {
                            LazyVStack(spacing: 10) {
                                ForEach(filteredFiles) { file in
                                    ipaRow(file, signed: false)
                                }
                            }
                        }
                        sectionTitle("Signed library")
                        if filteredSigned.isEmpty {
                            emptyState(icon: "checkmark.seal", title: "Nothing signed yet", subtitle: "Your signed IPAs will appear here, ready to export or share.")
                        } else {
                            LazyVStack(spacing: 10) {
                                ForEach(filteredSigned) { file in
                                    ipaRow(file, signed: true)
                                }
                            }
                        }
                    }.padding(16)
                }
            }
            .navigationTitle("Elyra")
            .navigationBarTitleDisplayMode(.large)
            .alert("OTA install failed", isPresented: Binding(get: { installError != nil }, set: { if !$0 { installError = nil } })) {
                Button("OK", role: .cancel) { installError = nil }
            } message: { Text(installError ?? "") }
            .searchable(text: $query, prompt: "Search your library")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { importing = true } label: {
                        Image(systemName: "plus").font(.headline).padding(8)
                    }.accessibilityLabel("Import IPA files")
                }
            }
            .fileImporter(isPresented: $importing, allowedContentTypes: [.item], allowsMultipleSelection: true) { result in
                guard case .success(let urls) = result else { return }
                let ipaURLs = urls.filter { $0.pathExtension.lowercased() == "ipa" }
                ipaURLs.forEach(lib.importIPA)
                if ipaURLs.isEmpty && !urls.isEmpty {
                    // The iOS document picker can browse files exposed by other apps.
                }
            }
            .sheet(isPresented: Binding(get: { !signing.isEmpty }, set: { if !$0 { signing = [] } })) {
                BatchSignSheet(ipas: signing)
            }
            .sheet(item: Binding(get: { shareURL.map(ShareItem.init) }, set: { _ in shareURL = nil })) {
                ShareSheet(url: $0.url)
            }
        }
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Image(systemName: "sparkles").font(.title2)
                Text("IPA WORKSPACE").font(.caption.weight(.bold)).tracking(1.4)
                Spacer()
                Text("BETA").font(.caption2.bold()).padding(.horizontal, 9).padding(.vertical, 5)
                    .background(.white.opacity(0.16), in: Capsule())
            }.foregroundStyle(.white.opacity(0.85))
            Text("Everything for\nyour apps.").font(.system(size: 34, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
            Text("Import, customize, sign and export — all in one place.")
                .font(.subheadline).foregroundStyle(.white.opacity(0.78))
            Button { importing = true } label: {
                Label("Import IPA files", systemImage: "plus")
                    .font(.headline).foregroundStyle(Theme.ember)
                    .padding(.horizontal, 18).padding(.vertical, 12)
                    .background(.white, in: Capsule())
            }.padding(.top, 4)
        }.padding(20).frame(maxWidth: .infinity, alignment: .leading)
            .background(LinearGradient(colors: [Theme.ember, Theme.crimson, Theme.flare.opacity(0.85)],
                                       startPoint: .topLeading, endPoint: .bottomTrailing),
                        in: RoundedRectangle(cornerRadius: 26, style: .continuous))
    }

    private func stat(_ title: String, value: Int, icon: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon).font(.title3).foregroundStyle(Theme.amber)
            VStack(alignment: .leading, spacing: 2) {
                Text("\(value)").font(.title2.bold()).foregroundStyle(.white)
                Text(title).font(.caption).foregroundStyle(.white.opacity(0.7))
            }
            Spacer(minLength: 0)
        }.padding(14).frame(maxWidth: .infinity, alignment: .leading).glassCard()
    }

    private func sectionTitle(_ title: String) -> some View {
        Text(title).font(.title3.bold()).foregroundStyle(.white)
    }

    private func emptyState(icon: String, title: String, subtitle: String) -> some View {
        VStack(spacing: 8) {
            Image(systemName: icon).font(.system(size: 28)).foregroundStyle(.white.opacity(0.7))
            Text(title).font(.headline).foregroundStyle(.white)
            Text(subtitle).font(.caption).foregroundStyle(.white.opacity(0.7)).multilineTextAlignment(.center)
        }.frame(maxWidth: .infinity).padding(22).glassCard()
    }

    private func ipaRow(_ file: IPAFile, signed: Bool) -> some View {
        HStack(spacing: 12) {
            Image(systemName: signed ? "checkmark.seal.fill" : "app.gift.fill")
                .font(.title2).foregroundStyle(signed ? .green : Theme.amber)
                .frame(width: 42, height: 42).background(.white.opacity(0.09), in: RoundedRectangle(cornerRadius: 12))
            VStack(alignment: .leading, spacing: 4) {
                Text(file.name).font(.subheadline.weight(.semibold)).foregroundStyle(.white).lineLimit(1)
                Text(ByteCountFormatter.string(fromByteCount: file.size, countStyle: .file))
                    .font(.caption).foregroundStyle(.white.opacity(0.65))
            }
            Spacer(minLength: 4)
            if signed {
                VStack(spacing: 6) {
                    Button {
                        Task {
                            do { try await ota.install(file.url) }
                            catch { installError = error.localizedDescription }
                        }
                    } label: {
                        Label("Install", systemImage: "arrow.down.app")
                            .font(.caption.weight(.semibold)).padding(.horizontal, 8).padding(.vertical, 6)
                    }.buttonStyle(.borderedProminent).tint(Theme.flare)
                    Button { shareURL = file.url } label: {
                        Label("Export", systemImage: "square.and.arrow.up")
                            .font(.caption.weight(.semibold)).padding(.horizontal, 8).padding(.vertical, 6)
                    }.buttonStyle(.bordered).tint(.white)
                }
            } else {
                Button { signing = [file] } label: {
                    Text("Sign").font(.caption.weight(.bold)).padding(.horizontal, 13).padding(.vertical, 8)
                }.buttonStyle(.borderedProminent).tint(Theme.flare)
            }
        }.padding(12).glassCard(radius: 18)
            .contextMenu {
                if !signed { Button("Sign", systemImage: "signature") { signing = [file] } }
                else { Button("Share / Export", systemImage: "square.and.arrow.up") { shareURL = file.url } }
                Button("Delete", systemImage: "trash", role: .destructive) { lib.delete(file) }
            }
    }
}

struct ShareItem: Identifiable { let url: URL; var id: URL { url } }
struct ShareSheet: UIViewControllerRepresentable {
    let url: URL
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: [url], applicationActivities: nil)
    }
    func updateUIViewController(_ c: UIActivityViewController, context: Context) {}
}

struct BatchSignSheet: View {
    let ipas: [IPAFile]
    @EnvironmentObject var certs: CertificateStore
    @EnvironmentObject var lib: LibraryStore
    @Environment(\.dismiss) private var dismiss
    @State private var certID: UUID?
    @State private var bundleID = ""
    @State private var displayName = ""
    @State private var version = ""
    @State private var compressOutput = true
    @State private var busy = false
    @State private var current = 0
    @State private var status = "Ready to sign"
    @State private var results: [URL] = []
    @State private var failures: [String] = []
    @State private var sharing = false

    private var selectedCert: SignCert? { certs.certs.first { $0.id == certID } }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack {
                        Image(systemName: "square.stack.3d.up.fill").foregroundStyle(Theme.flare)
                        VStack(alignment: .leading) {
                            Text("\(ipas.count) IPA\(ipas.count == 1 ? "" : "s") selected").font(.headline)
                            Text("Files will be signed one after another.").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
                Section("Signing identity") {
                    Picker("Certificate", selection: $certID) {
                        Text("Select certificate…").tag(UUID?.none)
                        ForEach(certs.certs) { cert in
                            Text(cert.name + (cert.isExpired ? " (expired)" : "")).tag(Optional(cert.id))
                        }
                    }
                    if let cert = selectedCert {
                        LabeledContent("Team", value: cert.team)
                        if cert.isExpired { Label("This certificate is expired", systemImage: "exclamationmark.triangle").foregroundStyle(.red) }
                    }
                }
                Section("App customization") {
                    TextField("Bundle ID override", text: $bundleID).textInputAutocapitalization(.never).autocorrectionDisabled()
                    TextField("Display name override", text: $displayName)
                    TextField("Version override", text: $version)
                    Text("Leave fields empty to keep each app's original value.").font(.caption).foregroundStyle(.secondary)
                }
                Section("Output") {
                    Toggle("Compress signed IPA", isOn: $compressOutput)
                    Text(compressOutput ? "Smaller files; takes longer to package." : "Faster packaging with no ZIP compression.")
                        .font(.caption).foregroundStyle(.secondary)
                    Label("Output is a standard .ipa archive", systemImage: "archivebox")
                        .font(.caption).foregroundStyle(.secondary)
                }
                if busy {
                    Section("Batch progress") {
                        ProgressView(value: Double(current), total: Double(max(ipas.count, 1)))
                        Text(status).font(.caption)
                        Text("\(current) of \(ipas.count) completed").font(.caption2).foregroundStyle(.secondary)
                    }
                }
                if !results.isEmpty {
                    Section("Completed (\(results.count))") {
                        ForEach(results, id: \.self) { url in
                            Label(url.lastPathComponent, systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                        }
                        Button("Share signed IPAs", systemImage: "square.and.arrow.up") { sharing = true }
                    }
                }
                if !failures.isEmpty {
                    Section("Failed (\(failures.count))") {
                        ForEach(Array(failures.enumerated()), id: \.offset) { item in
                            Text(item.element).font(.caption).foregroundStyle(.red)
                        }
                    }
                }
                Section {
                    Button {
                        Task { await runBatch() }
                    } label: {
                        HStack { Spacer(); if busy { ProgressView().tint(.white) }; Text(busy ? "Signing…" : "Sign \(ipas.count) IPA\(ipas.count == 1 ? "" : "s")").fontWeight(.semibold); Spacer() }
                    }.disabled(certID == nil || selectedCert?.isExpired == true || busy || ipas.isEmpty)
                }
            }
            .navigationTitle("Signing queue")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Done") { dismiss() }.disabled(busy) } }
            .sheet(isPresented: $sharing) { MultiShareSheet(urls: results) }
        }
    }

    @MainActor
    private func runBatch() async {
        guard let cert = selectedCert else { return }
        busy = true; current = 0; results = []; failures = []
        for ipa in ipas {
            status = "Signing \(ipa.name)…"
            do {
                let output = try await Signer.sign(
                    ipa: ipa.url, cert: cert, store: certs,
                    options: SignOptions(bundleID: bundleID, displayName: displayName,
                                         version: version, compressOutput: compressOutput)
                ) { message in
                    Task { @MainActor in status = "\(ipa.name): \(message)" }
                }
                results.append(output)
            } catch {
                failures.append("\(ipa.name): \(error.localizedDescription)")
            }
            current += 1
        }
        status = "Batch finished"
        busy = false
        lib.reload()
    }
}

struct MultiShareSheet: UIViewControllerRepresentable {
    let urls: [URL]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: urls, applicationActivities: nil)
    }
    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
