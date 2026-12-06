import SwiftUI

struct SettingsSheet: View {
    @Environment(GameViewModel.self) private var vm
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        @Bindable var vm = vm
        NavigationStack {
            Form {
                Section("Bàn cờ & Hiển thị") {
                    Picker("Chủ đề", selection: $vm.theme) {
                        ForEach(ChessTheme.allCases) { theme in
                            Text(theme.title).tag(theme)
                        }
                    }
                }

                Section("Âm thanh & Trợ lý") {
                    Toggle(isOn: $vm.isSoundEnabled) {
                        Label(
                            "Âm thanh",
                            systemImage: vm.isSoundEnabled ? "speaker.wave.2.fill" : "speaker.slash.fill"
                        )
                    }

                    Toggle(isOn: $vm.isHapticsEnabled) {
                        Label("Rung phản hồi", systemImage: "iphone.radiowaves.left.and.right")
                    }

                    Picker(selection: $vm.checkVoice) {
                        ForEach(CheckVoice.allCases) { voice in
                            Text(voice.title).tag(voice)
                        }
                    } label: {
                        Label("Giọng báo chiếu", systemImage: "waveform")
                    }

                    SecureField("Gemini API Key (tùy chọn)", text: $vm.geminiApiKey)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                }

                Section("Thông tin") {
                    NavigationLink {
                        CreditsView()
                    } label: {
                        Label("Bản quyền & Ghi công", systemImage: "doc.text")
                    }
                }
            }
            .scrollDismissesKeyboard(.never)
            .navigationTitle("Cài đặt")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Xong") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationContentInteraction(.scrolls)
    }
}

private struct CreditsView: View {
    var body: some View {
        List {
            Section("Chess-iOS") {
                Text("Ứng dụng Cờ Vua chuẩn luật FIDE với giao diện Liquid Glass (iOS 26), bàn cờ 2D SpriteKit, cùng engine AI thuần Swift.")
            }

            Section("Thiết kế & Tài nguyên") {
                Text("Chủ đề Tối Giản (Simple) sử dụng bộ bàn cờ và quân cờ từ Chess Simple Assets (Figma Community).")
            }

            Section("Âm thanh") {
                Text("Hiệu ứng âm thanh gỗ và giọng báo chiếu tạm thời được chuyển sang định dạng WAV PCM mono 44,1 kHz.")
            }
        }
        .navigationTitle("Bản quyền & Ghi công")
        .navigationBarTitleDisplayMode(.inline)
    }
}
