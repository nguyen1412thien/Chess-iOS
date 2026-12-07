import SwiftUI

struct CoachChatSheet: View {
    @Environment(GameViewModel.self) private var vm
    @Environment(\.dismiss) private var dismiss

    @State private var inputText = ""

    private enum ScrollTarget { case latest }

    private let quickPrompts = [
        "Gợi ý nước đi tốt nhất",
        "Đánh giá thế cờ hiện tại",
        "Nước vừa rồi ổn không?",
        "Chiến thuật cần lưu ý"
    ]

    private let pvpCoachChips = [
        "Gợi ý nước đi",
        "Đánh giá thế cờ",
        "Nước đi vừa rồi ổn không?"
    ]

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 10) {
                        if vm.mode == .pvp {
                            pvpChatContent
                        } else {
                            coachChatContent
                        }

                        Color.clear.frame(height: 1)
                            .id(ScrollTarget.latest)
                            .accessibilityHidden(true)
                    }
                    .padding()
                }
                .defaultScrollAnchor(.bottom, for: .initialOffset)
                .scrollDismissesKeyboard(.never)
                .onChange(of: vm.coachMessages.last?.id) {
                    proxy.scrollTo(ScrollTarget.latest, anchor: .bottom)
                }
                .onChange(of: vm.pvpTimeline.last?.id) {
                    proxy.scrollTo(ScrollTarget.latest, anchor: .bottom)
                }
                .onChange(of: vm.isCoachThinking) {
                    if vm.isCoachThinking {
                        proxy.scrollTo(ScrollTarget.latest, anchor: .bottom)
                    }
                }
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    composer
                }
            }
            .navigationTitle(vm.mode == .pvp ? "Trò chuyện" : "Trợ lý Cờ Vua")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { dismiss() } label: {
                        Image(systemName: "xmark")
                    }
                    .accessibilityLabel("Đóng")
                }
            }
            .onAppear {
                vm.isPvpChatOpen = (vm.mode == .pvp)
                vm.clearUnreadChat()
            }
            .onDisappear {
                vm.isPvpChatOpen = false
            }
        }
        .presentationDetents([.medium, .large])
        .presentationContentInteraction(.scrolls)
    }

    @ViewBuilder
    private var pvpChatContent: some View {
        if vm.pvpTimeline.isEmpty {
            Text("Nhắn tin trực tiếp với đối thủ trong phòng \(vm.pvpRoom?.code ?? "") hoặc hỏi nhanh Trợ lý riêng tư bên dưới.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .padding(.vertical, 4)
        }

        ForEach(vm.pvpTimeline) { msg in
            let isMine = msg.sender == .user
            HStack {
                if isMine { Spacer(minLength: 40) }
                VStack(alignment: isMine ? .trailing : .leading, spacing: 4) {
                    if msg.isPrivateCoach {
                        Label(
                            msg.sender == .coach ? "Trợ lý • Riêng tư" : "Hỏi Trợ lý • Riêng tư",
                            systemImage: "sparkles"
                        )
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(vm.theme.accentColor)
                    } else if msg.sender == .opponent, let senderName = msg.senderName {
                        Text(senderName)
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }

                    Text(.init(msg.text))
                        .font(.subheadline)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(
                            isMine
                                ? AnyShapeStyle(vm.theme.accentColor.opacity(0.35))
                                : AnyShapeStyle(.ultraThinMaterial)
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 14))

                    if msg.isPrivateCoach, let move = msg.suggestedMove {
                        Button {
                            vm.highlightSuggestedMove(move)
                            dismiss()
                        } label: {
                            Label("Xem nước \(move.uci) trên bàn cờ", systemImage: "arrow.up.right.circle")
                                .font(.caption2.weight(.semibold))
                        }
                        .buttonStyle(.glass)
                    }
                }
                if !isMine { Spacer(minLength: 40) }
            }
        }

        if vm.isCoachThinking {
            HStack(spacing: 6) {
                ProgressView().controlSize(.small)
                Text("Trợ lý đang phân tích…")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    @ViewBuilder
    private var coachChatContent: some View {
        if vm.coachMessages.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text("Trợ lý Cờ Vua sẵn sàng hỗ trợ phân tích thế cờ, gợi ý nước đi chuẩn SAN và chiến thuật.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Text(vm.geminiApiKey.isEmpty ? "Chế độ: Phân tích Offline (ChessAI)" : "Chế độ: Gemini AI + ChessAI")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
            .padding(.vertical, 4)
        }

        ForEach(vm.coachMessages) { msg in
            chatBubble(msg)
        }

        if vm.isCoachThinking {
            HStack(spacing: 6) {
                ProgressView().controlSize(.small)
                Text("Trợ lý đang phân tích…")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var composer: some View {
        VStack(spacing: 8) {
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    let chips = vm.mode == .pvp ? pvpCoachChips : quickPrompts
                    ForEach(chips, id: \.self) { chip in
                        Button(chip) {
                            if vm.mode == .pvp {
                                vm.sendPrivateCoachPrompt(chip)
                            } else {
                                vm.askCoach(chip)
                            }
                        }
                        .font(.caption.weight(.medium))
                        .buttonStyle(.glass)
                        .disabled(vm.isCoachThinking)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 4)
            }
            .scrollIndicators(.hidden)

            HStack(spacing: 8) {
                TextField(vm.mode == .pvp ? "Nhắn tin với đối thủ…" : "Hỏi về thế cờ…", text: $inputText, axis: .vertical)
                    .lineLimit(1...4)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .glassEffect(.regular, in: .capsule)

                Button(action: send) {
                    Label("Gửi", systemImage: "arrow.up")
                        .labelStyle(.iconOnly)
                        .frame(minWidth: 28, minHeight: 28)
                }
                .buttonStyle(.glassProminent)
                .buttonBorderShape(.circle)
                .disabled((vm.mode != .pvp && vm.isCoachThinking) || inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .padding(.horizontal, 12)
        }
        .padding(.vertical, 8)
    }

    private func send() {
        let message = inputText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !message.isEmpty else { return }
        inputText = ""
        if vm.mode == .pvp {
            vm.sendPvpChat(message)
        } else {
            vm.askCoach(message)
        }
    }

    @ViewBuilder
    private func chatBubble(_ msg: ChatMessage) -> some View {
        let isUser = msg.isUser
        HStack {
            if isUser { Spacer(minLength: 40) }
            VStack(alignment: isUser ? .trailing : .leading, spacing: 6) {
                Text(.init(msg.text))
                    .font(.subheadline)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(
                        isUser
                            ? AnyShapeStyle(vm.theme.accentColor.opacity(0.35))
                            : AnyShapeStyle(.ultraThinMaterial)
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 14))

                if let move = msg.suggestedMove {
                    Button {
                        vm.highlightSuggestedMove(move)
                        dismiss()
                    } label: {
                        Label("Xem nước \(move.uci) trên bàn cờ", systemImage: "arrow.up.right.circle")
                            .font(.caption2.weight(.semibold))
                    }
                    .buttonStyle(.glass)
                }
            }
            if !isUser { Spacer(minLength: 40) }
        }
    }
}
