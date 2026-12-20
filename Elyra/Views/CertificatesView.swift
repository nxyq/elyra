import SwiftUI
import UniformTypeIdentifiers

struct CertificatesView: View {
    @EnvironmentObject var store: CertificateStore
    @State private var adding = false
    var body: some View {
        NavigationStack {
            ZStack {
                ElyraBackground()
                ScrollView { LazyVStack(spacing: 12) {
                    ForEach(store.certs) { c in
                        HStack {
                            Image(systemName: c.isExpired ? "xmark.seal.fill" : "checkmark.seal.fill").font(.title2)
                                .foregroundStyle(c.isExpired ? .red : .green)
                            VStack(alignment: .leading) {
                                Text(c.name).font(.headline); Text(c.team).font(.caption).foregroundStyle(.secondary)
                                if let e = c.expiry { Text("Expires \(e.formatted(date: .abbreviated, time: .omitted))").font(.caption2).foregroundStyle(.secondary) }
                            }; Spacer()
                        }.padding().glassCard().contextMenu { Button("Delete", role: .destructive) { store.remove(c) } }
                    }
                    if store.certs.isEmpty { Text("No certificates. Tap + to import a .p12 and .mobileprovision.").foregroundStyle(.secondary).padding() }
                }.padding() }
            }
            .navigationTitle("Certificates")
            .toolbar { Button { adding = true } label: { Image(systemName: "plus") } }
            .sheet(isPresented: $adding) { AddCertSheet() }
        }
    }
}

struct AddCertSheet: View {
    @EnvironmentObject var store: CertificateStore
    @Environment(\.dismiss) var dismiss
    @State private var name = ""; @State private var password = ""
    @State private var p12: Data?; @State private var prov: Data?
    @State private var pick: Kind?; @State private var error: String?
    enum Kind: Identifiable { case p12, prov; var id: Int { hashValue } }

    var body: some View {
        NavigationStack {
            Form {
                TextField("Name (optional)", text: $name)
                Button(p12 == nil ? "Choose .p12" : "✓ .p12 selected") { pick = .p12 }
                Button(prov == nil ? "Choose .mobileprovision" : "✓ profile selected") { pick = .prov }
                SecureField("Certificate password", text: $password)
                if let error { Text(error).foregroundStyle(.red) }
                Button("Import") {
                    do { try store.add(name: name, p12Data: p12!, provData: prov!, password: password); dismiss() }
                    catch { self.error = error.localizedDescription }
                }.disabled(p12 == nil || prov == nil)
            }
            .navigationTitle("Add certificate").toolbar { Button("Cancel") { dismiss() } }
            .fileImporter(isPresented: Binding(get: { pick != nil }, set: { if !$0 { pick = nil } }), allowedContentTypes: [.item]) { r in
                guard case .success(let u) = r else { return }
                let s = u.startAccessingSecurityScopedResource(); defer { if s { u.stopAccessingSecurityScopedResource() } }
                let d = try? Data(contentsOf: u)
                if pick == .p12 { p12 = d } else { prov = d }
            }
        }
    }
}
