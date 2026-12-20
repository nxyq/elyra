import SwiftUI

struct SourcesView: View {
    @EnvironmentObject var sources: SourcesStore
    @EnvironmentObject var lib: LibraryStore
    @State private var adding = false; @State private var urlText = ""
    @State private var error: String?; @State private var query = ""
    @State private var busyID: String?

    var body: some View {
        NavigationStack {
            ZStack {
                ElyraBackground()
                ScrollView { LazyVStack(spacing: 12, pinnedViews: []) {
                    ForEach(sources.repos) { r in
                        Text(r.name).font(.title3.bold()).frame(maxWidth: .infinity, alignment: .leading)
                            .contextMenu { Button("Remove", role: .destructive) { sources.remove(r) } }
                        ForEach((sources.apps[r.id] ?? []).filter { query.isEmpty || $0.name.localizedCaseInsensitiveContains(query) }) { a in
                            HStack {
                                AsyncImage(url: a.iconURL) { $0.resizable() } placeholder: { Color.gray.opacity(0.3) }
                                    .frame(width: 48, height: 48).clipShape(RoundedRectangle(cornerRadius: 11))
                                VStack(alignment: .leading) { Text(a.name).font(.headline); Text(a.subtitle ?? a.bundleID).font(.caption).foregroundStyle(.secondary).lineLimit(1) }
                                Spacer()
                                if busyID == a.id { ProgressView() } else {
                                    Button("Get") { Task { busyID = a.id; try? await lib.download(a); busyID = nil } }.buttonStyle(.borderedProminent)
                                }
                            }.padding().glassCard()
                        }
                    }
                    if sources.repos.isEmpty { Text("Add a source URL (AltStore-style JSON).").foregroundStyle(.secondary).padding() }
                }.padding() }
            }
            .navigationTitle("Sources").searchable(text: $query)
            .toolbar { Button { adding = true } label: { Image(systemName: "plus") } }
            .refreshable { for r in sources.repos { await sources.refresh(r) } }
            .task { for r in sources.repos where sources.apps[r.id] == nil { await sources.refresh(r) } }
            .alert("Add source", isPresented: $adding) {
                TextField("https://…/repo.json", text: $urlText).textInputAutocapitalization(.never)
                Button("Add") { Task { do { try await sources.add(urlText); urlText = "" } catch { self.error = error.localizedDescription } } }
                Button("Cancel", role: .cancel) {}
            }
            .alert("Error", isPresented: Binding(get: { error != nil }, set: { _ in error = nil })) { Button("OK") {} } message: { Text(error ?? "") }
        }
    }
}
