import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var lib: LibraryStore
    var body: some View {
        NavigationStack {
            ZStack {
                ElyraBackground()
                List {
                    Section("Storage") {
                        Button("Clear signed IPAs", role: .destructive) { lib.signed.forEach(lib.delete) }
                        Button("Clear imported IPAs", role: .destructive) { lib.files.forEach(lib.delete) }
                    }
                    Section("About") {
                        LabeledContent("App", value: "Elyra"); LabeledContent("Bundle ID", value: "nya.elyra.ps")
                    }
                }.scrollContentBackground(.hidden)
            }.navigationTitle("Settings")
        }
    }
}
