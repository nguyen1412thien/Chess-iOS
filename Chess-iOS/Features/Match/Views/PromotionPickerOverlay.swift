import SwiftUI

struct PromotionPickerOverlay: View {
    @Environment(GameViewModel.self) private var vm

    let side: Side
    let onSelect: (PieceKind) -> Void
    let onCancel: () -> Void

    var body: some View {
        ZStack {
            Color.black.opacity(0.35)
                .ignoresSafeArea()
                .onTapGesture(perform: onCancel)

            VStack(spacing: 14) {
                Text("Chọn quân phong cấp")
                    .font(.headline)

                HStack(spacing: 12) {
                    ForEach(PieceKind.promotionOptions, id: \.self) { kind in
                        let piece = Piece(side: side, kind: kind)
                        Button {
                            onSelect(kind)
                        } label: {
                            VStack(spacing: 6) {
                                if vm.theme.isAnimatedPixelTheme,
                                   let spec = vm.theme.pixelSpec,
                                   let uiImg = PixelSpriteAnimator.shared.previewImage(
                                       assetName: vm.theme.pieceResourceName(for: piece),
                                       spec: spec
                                   ) {
                                    Image(uiImage: uiImg)
                                        .interpolation(.none)
                                        .resizable()
                                        .scaledToFit()
                                        .frame(width: 44, height: 44)
                                } else {
                                    Text(piece.symbol)
                                        .font(.system(size: 36))
                                }
                                Text(kind.vietnameseName)
                                    .font(.caption.weight(.semibold))
                            }
                            .frame(width: 64, height: 74)
                            .contentShape(.rect(cornerRadius: 16))
                        }
                        .buttonStyle(.plain)
                        .chessGlass(RoundedRectangle(cornerRadius: 16), interactive: true)
                    }
                }

                Button("Hủy", role: .cancel, action: onCancel)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)
            }
            .padding(20)
            .chessGlass(RoundedRectangle(cornerRadius: 24))
            .shadow(color: .black.opacity(0.35), radius: 20)
        }
    }
}
