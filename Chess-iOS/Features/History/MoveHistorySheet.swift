import SwiftUI
import UIKit

struct MoveHistorySheet: View {
    @Environment(GameViewModel.self) private var vm
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    @State private var copiedPGN = false

    private var currentPly: Int { vm.replayIndex ?? vm.history.count }

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                ReplayControls(onAction: { dismiss() })

                if vm.history.isEmpty {
                    ContentUnavailableView(
                        "Chưa có nước đi",
                        systemImage: "checkerboard.rectangle",
                        description: Text("Hãy đi nước đầu tiên trên bàn cờ.")
                    )
                } else {
                    ScrollViewReader { proxy in
                        List {
                            ForEach(Array(vm.history.enumerated()), id: \.element.id) { idx, rec in
                                let stepNum = idx + 1
                                let isCurrent = currentPly == stepNum
                                Button {
                                    vm.jumpToReplay(stepNum)
                                    dismiss()
                                } label: {
                                    let row = dynamicTypeSize.isAccessibilitySize
                                        ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
                                        : AnyLayout(HStackLayout(spacing: 8))
                                    row {
                                        Text("\(stepNum).")
                                            .font(.caption.monospacedDigit())
                                            .foregroundStyle(.secondary)
                                            .frame(minWidth: 24, alignment: .leading)

                                        Circle()
                                            .fill(rec.piece.side == .white ? Color.white : Color(white: 0.25))
                                            .overlay(Circle().stroke(.primary.opacity(0.35), lineWidth: 1))
                                            .frame(width: 9, height: 9)
                                            .accessibilityLabel(rec.piece.side.displayName)

                                        Text(rec.san)
                                            .font(.body.monospaced().weight(.semibold))

                                        if let cap = rec.captured {
                                            Text("ăn \(cap.kind.vietnameseName)")
                                                .font(.caption)
                                                .foregroundStyle(.orange)
                                        }

                                        if rec.isCheck || rec.isCheckmate {
                                            Text("Chiếu!")
                                                .font(.caption2.bold())
                                                .padding(.horizontal, 6)
                                                .padding(.vertical, 2)
                                                .background(.red.opacity(0.25))
                                                .foregroundStyle(.red)
                                                .clipShape(Capsule())
                                        }

                                        if !dynamicTypeSize.isAccessibilitySize { Spacer(minLength: 0) }
                                        if isCurrent {
                                            Image(systemName: "eye.fill")
                                                .font(.caption)
                                                .foregroundStyle(.secondary)
                                                .accessibilityHidden(true)
                                        }
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .contentShape(.rect)
                                }
                                .accessibilityAddTraits(isCurrent ? .isSelected : [])
                                .tint(.primary)
                                .id(stepNum)
                            }
                        }
                        .listStyle(.plain)
                        .onChange(of: currentPly, initial: true) {
                            proxy.scrollTo(max(1, currentPly), anchor: .center)
                        }
                    }
                }
            }
            .padding(.top, 8)
            .navigationTitle("Biên bản (\(vm.history.count) nước)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        let whiteName = vm.mode == .ai && vm.playerSide == .black ? "Chess AI (\(vm.aiLevel.shortTitle))" : "Trắng"
                        let blackName = vm.mode == .ai && vm.playerSide == .white ? "Chess AI (\(vm.aiLevel.shortTitle))" : "Đen"
                        let pgnText = ChessEngine.pgn(moves: vm.history, outcome: vm.outcome, white: whiteName, black: blackName)
                        UIPasteboard.general.string = pgnText
                        copiedPGN = true
                    } label: {
                        Label(copiedPGN ? "Đã chép PGN" : "Sao chép PGN", systemImage: copiedPGN ? "checkmark" : "doc.on.doc")
                            .labelStyle(.iconOnly)
                    }
                    .disabled(vm.history.isEmpty)
                }

                ToolbarItem(placement: .topBarTrailing) {
                    Button { dismiss() } label: {
                        Image(systemName: "xmark")
                    }
                    .accessibilityLabel("Đóng")
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}
