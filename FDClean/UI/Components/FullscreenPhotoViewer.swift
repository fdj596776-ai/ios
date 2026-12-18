import SwiftUI

struct FullscreenPhotoViewer: View {
    let analyzedPhoto: AnalyzedPhoto
    let isSelected: Bool
    let isBestShot: Bool
    let onToggleSelect: () -> Unit
    let onDismiss: () -> Unit

    @State private var scale: CGFloat = 1.0
    @State private var lastScale: CGFloat = 1.0
    @State private var offset: CGSize = .zero
    @State private var lastOffset: CGSize = .zero

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            GeometryReader { geo in
                PhotoAssetImageView(
                    assetId: analyzedPhoto.id,
                    targetSize: CGSize(width: geo.size.width * 2, height: geo.size.height * 2),
                    contentMode: .fit
                )
                .frame(width: geo.size.width, height: geo.size.height)
                .scaleEffect(scale)
                .offset(offset)
                .gesture(
                    MagnificationGesture()
                        .onChanged { value in
                            scale = min(5.0, max(1.0, lastScale * value))
                        }
                        .onEnded { _ in
                            lastScale = scale
                            if scale <= 1.05 {
                                withAnimation(.spring()) {
                                    scale = 1.0
                                    lastScale = 1.0
                                    offset = .zero
                                    lastOffset = .zero
                                }
                            }
                        }
                )
                .simultaneousGesture(
                    DragGesture()
                        .onChanged { value in
                            guard scale > 1.05 else { return }
                            offset = CGSize(
                                width: lastOffset.width + value.translation.width,
                                height: lastOffset.height + value.translation.height
                            )
                        }
                        .onEnded { _ in
                            lastOffset = offset
                        }
                )
                .onTapGesture(count: 2) {
                    withAnimation(.spring()) {
                        if scale > 1.2 {
                            scale = 1.0
                            lastScale = 1.0
                            offset = .zero
                            lastOffset = .zero
                        } else {
                            scale = 2.6
                            lastScale = 2.6
                        }
                    }
                }
            }

            // Top bar
            VStack {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(analyzedPhoto.photo.displayName)
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(.white)
                            .lineLimit(1)
                        Text(FormatUtils.formatDate(analyzedPhoto.photo.creationDate))
                            .font(.caption)
                            .foregroundColor(FDTheme.textSecondary)
                    }
                    Spacer()
                    Button(action: onDismiss) {
                        Image(systemName: "xmark")
                            .font(.body.weight(.semibold))
                            .foregroundColor(.white)
                            .frame(width: 40, height: 40)
                            .background(FDTheme.surface.opacity(0.85))
                            .clipShape(Circle())
                    }
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 12)
                .background(
                    LinearGradient(
                        colors: [Color.black.opacity(0.85), Color.clear],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )

                Spacer()

                // Bottom metadata & thumb toggle button
                VStack(alignment: .leading, spacing: 12) {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            if isBestShot {
                                Label("Mejor toma", systemImage: "star.fill")
                                    .font(.caption.bold())
                                    .foregroundColor(FDTheme.bestShotGold)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .background(FDTheme.bestShotContainer)
                                    .clipShape(RoundedRectangle(cornerRadius: 8))
                            }
                            metaPill(FormatUtils.formatBytes(analyzedPhoto.photo.sizeBytes))
                            metaPill(FormatUtils.formatResolution(width: analyzedPhoto.photo.width, height: analyzedPhoto.photo.height))
                            metaPill("Nitidez \(Int(analyzedPhoto.sharpnessScore))")
                        }
                    }

                    Text(String(format: "Pellizca o toca dos veces para hacer zoom (%.1fx)", scale))
                        .font(.caption2)
                        .foregroundColor(FDTheme.textSecondary)

                    Button(action: onToggleSelect) {
                        Label(
                            isSelected ? "Marcada para papelera (tocar para conservar)" : "Marcar para papelera",
                            systemImage: isSelected ? "checkmark.circle.fill" : "circle"
                        )
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(isSelected ? Color(hex: 0x1A0708) : FDTheme.textPrimary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .background(isSelected ? FDTheme.dangerRed : FDTheme.surface)
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 18)
                .background(
                    LinearGradient(
                        colors: [Color.clear, Color.black.opacity(0.92)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
            }
        }
    }

    private func metaPill(_ text: String) -> some View {
        Text(text)
            .font(.caption.weight(.medium))
            .foregroundColor(.white)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(FDTheme.surface.opacity(0.85))
            .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}
