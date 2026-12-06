import SwiftUI

struct AISetupSheet: View {
    @Environment(GameViewModel.self) private var vm
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    @State private var selectedLevel: AILevel = .club
    @State private var selectedSide: AIPreferredSide = .white

    let onStart: () -> Void

    var body: some View {
        NavigationStack {
            Form {
                Picker("Cấp độ AI", selection: $selectedLevel) {
                    ForEach(AILevel.allCases) { level in
                        Text(level.title).tag(level)
                    }
                }

                Picker("Chọn phe", selection: $selectedSide) {
                    ForEach(AIPreferredSide.allCases) { option in
                        Text(option.title).tag(option)
                    }
                }

                Button("Bắt đầu ván đấu") {
                    vm.aiLevel = selectedLevel
                    vm.preferredAISide = selectedSide.resolvedSide
                    vm.startNewGame(mode: .ai, preferredSide: selectedSide.resolvedSide)
                    dismiss()
                    onStart()
                }
                .frame(maxWidth: .infinity)
                .fontWeight(.semibold)
            }
            .contentMargins(.top, 0, for: .scrollContent)
            .navigationTitle("Chơi với máy")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { dismiss() } label: {
                        Label("Đóng", systemImage: "xmark")
                            .labelStyle(.iconOnly)
                    }
                }
            }
            .onAppear {
                selectedLevel = vm.aiLevel
                switch vm.preferredAISide {
                case .white: selectedSide = .white
                case .black: selectedSide = .black
                case nil: selectedSide = .random
                }
            }
        }
        .presentationDetents(dynamicTypeSize.isAccessibilitySize ? [.large] : [.height(245), .large])
    }
}
