import SwiftUI

@main
struct ElyraApp: App {
    @StateObject var certs = CertificateStore()
    @StateObject var sources = SourcesStore()
    @StateObject var library = LibraryStore()
    var body: some Scene {
        WindowGroup {
            TabView {
                LibraryView().tabItem { Label("Library", systemImage: "square.stack.3d.up") }
                SourcesView().tabItem { Label("Sources", systemImage: "globe") }
                CertificatesView().tabItem { Label("Certificates", systemImage: "checkmark.seal") }
                SettingsView().tabItem { Label("Settings", systemImage: "gearshape") }
            }
            .environmentObject(certs).environmentObject(sources).environmentObject(library)
            .onOpenURL { url in library.importIPA(url) }
            .tint(Theme.flare)
            .preferredColorScheme(.dark)
        }
    }
}
