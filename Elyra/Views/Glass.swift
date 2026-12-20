import SwiftUI

struct ElyraBackground: View {
    var body: some View {
        LinearGradient(colors: [Theme.ember, Theme.crimson.opacity(0.9), Theme.flare.opacity(0.85), Theme.amber.opacity(0.7)],
                       startPoint: .topLeading, endPoint: .bottomTrailing).ignoresSafeArea()
    }
}

extension View {
    /// Liquid Glass on iOS 26+, frosted material fallback below.
    @ViewBuilder func glassCard(radius: CGFloat = 22) -> some View {
        if #available(iOS 26.0, *) {
            self.glassEffect(.regular, in: .rect(cornerRadius: radius))
        } else {
            self.background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).stroke(.white.opacity(0.2)))
        }
    }
}

struct GlassButton: View {
    var title: String; var icon: String; var action: () -> Void
    var body: some View {
        Button(action: action) { Label(title, systemImage: icon).font(.headline).padding(.horizontal, 18).padding(.vertical, 12) }
            .glassCard(radius: 18).foregroundStyle(.primary)
    }
}
