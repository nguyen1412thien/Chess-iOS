import SwiftUI

struct ThemeBackdropView: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ZStack {
            LinearGradient(
                colors: colorScheme == .dark
                    ? [
                        Color(red: 0.13, green: 0.09, blue: 0.07),
                        Color(red: 0.08, green: 0.05, blue: 0.04)
                    ]
                    : [
                        Color(red: 0.96, green: 0.92, blue: 0.86),
                        Color(red: 0.89, green: 0.81, blue: 0.70)
                    ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            RadialGradient(
                colors: [
                    WoodTheme.accentColor.opacity(colorScheme == .dark ? 0.14 : 0.22),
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
