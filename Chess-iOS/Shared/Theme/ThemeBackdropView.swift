import SwiftUI

struct ThemeBackdropView: View {
    @Environment(\.colorScheme) private var colorScheme
    var theme: ChessTheme = .simpleModern

    var body: some View {
        ZStack {
            LinearGradient(
                colors: theme.backdropColors(for: colorScheme),
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            RadialGradient(
                colors: [
                    theme.accentColor.opacity(colorScheme == .dark ? 0.16 : 0.22),
                    .clear
                ],
                center: .top,
                startRadius: 30,
                endRadius: 420
            )
        }
        .ignoresSafeArea()
    }
}
