import SwiftUI

@main
struct ChessApp: App {
    @State private var gameViewModel = GameViewModel()

    var body: some Scene {
        WindowGroup {
            MatchView()
                .environment(gameViewModel)
        }
    }
}
