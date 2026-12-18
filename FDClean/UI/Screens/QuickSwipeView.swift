import SwiftUI
import UIKit

struct QuickSwipeView: View {
    @ObservedObject var viewModel: MainViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var dragOffset: CGSize = .zero

    var body: some View {
        let qs = viewModel.quickSwipe
        let total = max(1, qs.queue.count)
        let progress = min(1.0, max(0.0, Double(qs.currentIndex) / Double(total)))

        VStack(spacing: 14) {
            // Top Bar
            VStack(spacing: 10) {
                HStack {
                    Button { dismiss() } label: {
                        Image(systemName: "chevron.left")
                            .font(.body.weight(.semibold))
                            .foregroundColor(FDTheme.textPrimary)
                            .frame(width: 40, height: 40)
                            .background(FDTheme.surface)
                            .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        Text("Revisión rápida")
                            .font(.headline)
                            .foregroundColor(FDTheme.textPrimary)
                        Text(qs.category?.visual.title ?? "Todas las sugeridas")
                            .font(.caption)
                            .foregroundColor(FDTheme.textSecondary)
                    }

                    Spacer()

                    Text("\(min(qs.currentIndex, qs.queue.count)) / \(qs.queue.count)")
                        .font(.caption.bold())
                        .foregroundColor(FDTheme.textPrimary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(FDTheme.surface)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                }

                ProgressView(value: progress)
                    .tint(FDTheme.brandPrimary)
            }
            .padding(.horizontal, 18)
            .padding(.top, 8)

            // Card Stack
            ZStack {
                if let current = qs.currentPhoto {
                    if let next = qs.nextPhoto {
                        swipeCard(photo: next, dragX: 0)
                            .scaleEffect(0.94 + min(0.05, abs(dragOffset.width) / 2600))
                            .opacity(0.65)
                            .allowsHitTesting(false)
                    }

                    swipeCard(photo: current, dragX: dragOffset.width)
                        .offset(x: dragOffset.width, y: dragOffset.height * 0.2)
                        .rotationEffect(.degrees(Double(dragOffset.width) / 22.0))
                        .gesture(
                            DragGesture()
                                .onChanged { value in
                                    dragOffset = value.translation
                                }
                                .onEnded { value in
                                    if value.translation.width <= -115 {
                                        commitSwipe(toTrash: true)
                                    } else if value.translation.width >= 115 {
                                        commitSwipe(toTrash: false)
                                    } else {
                                        withAnimation(.spring(response: 0.35, dampingFraction: 0.72)) {
                                            dragOffset = .zero
                                        }
                                    }
                                }
                        )
                } else {
                    let count = qs.stagedTrashPhotos.count
                    EmptyStateCard(
                        sfSymbol: count > 0 ? "trash" : "checkmark.circle.fill",
                        iconTint: count > 0 ? FDTheme.dangerRed : FDTheme.successGreen,
                        iconContainer: count > 0 ? FDTheme.dangerRedContainer : FDTheme.successGreenContainer,
                        title: "¡Revisión completada!",
                        description: count > 0
                            ? "Marcaste \(count) \(count == 1 ? "foto" : "fotos") (\(FormatUtils.formatBytes(qs.stagedTrashBytes))) para enviar a Eliminado recientemente."
                            : "Decidiste conservar todas las fotos revisadas.",
                        actionLabel: count > 0 ? "Enviar a papelera" : "Volver",
                        onAction: count > 0 ? viewModel.requestTrashConfirmationForQuickSwipe : { dismiss() }
                    )
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.horizontal, 18)

            // Bottom One-Handed Thumb Controls
            VStack(spacing: 12) {
                if let current = qs.currentPhoto {
                    HStack(spacing: 22) {
                        circleButton(
                            symbol: "trash",
                            bg: FDTheme.dangerRedContainer,
                            fg: FDTheme.dangerRed,
                            size: 62
                        ) {
                            commitSwipe(toTrash: true)
                        }

                        circleButton(
                            symbol: "arrow.uturn.backward",
                            bg: FDTheme.surface,
                            fg: qs.history.isEmpty ? FDTheme.textMuted : FDTheme.textPrimary,
                            size: 46
                        ) {
                            viewModel.undoLastSwipe()
                        }
                        .disabled(qs.history.isEmpty)

                        circleButton(
                            symbol: "magnifyingglass",
                            bg: FDTheme.surface,
                            fg: FDTheme.textPrimary,
                            size: 46
                        ) {
                            viewModel.previewPhoto = current
                        }

                        circleButton(
                            symbol: "checkmark",
                            bg: FDTheme.successGreenContainer,
                            fg: FDTheme.successGreen,
                            size: 62
                        ) {
                            commitSwipe(toTrash: false)
                        }
                    }
                }

                if !qs.stagedTrashPhotos.isEmpty {
                    Button(action: viewModel.requestTrashConfirmationForQuickSwipe) {
                        Label(
                            "Enviar \(qs.stagedTrashPhotos.count) a papelera (\(FormatUtils.formatBytes(qs.stagedTrashBytes)))",
                            systemImage: "trash"
                        )
                        .font(.subheadline.bold())
                        .foregroundColor(Color(hex: 0x1A0708))
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .background(FDTheme.dangerRed)
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    }
                } else if qs.currentPhoto != nil {
                    Text("Desliza ← para Papelera   ·   Desliza → para Conservar")
                        .font(.caption)
                        .foregroundColor(FDTheme.textSecondary)
                }
            }
            .padding(.horizontal, 18)
            .padding(.bottom, 12)
        }
        .background(FDTheme.background.ignoresSafeArea())
        .navigationBarHidden(true)
    }

    private func commitSwipe(toTrash: Bool) {
        let feedback = UIImpactFeedbackGenerator(style: .light)
        feedback.impactOccurred()
        withAnimation(.easeOut(duration: 0.18)) {
            dragOffset = CGSize(width: toTrash ? -520 : 520, height: 0)
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) {
            dragOffset = .zero
            viewModel.swipeCurrentPhoto(sendToTrash: toTrash)
        }
    }

    private func swipeCard(photo: AnalyzedPhoto, dragX: CGFloat) -> some View {
        let trashAlpha = min(1.0, max(0.0, Double(-dragX) / 140.0))
        let keepAlpha = min(1.0, max(0.0, Double(dragX) / 140.0))
        let borderColor: Color = trashAlpha > 0.2
            ? FDTheme.dangerRed.opacity(trashAlpha)
            : (keepAlpha > 0.2 ? FDTheme.successGreen.opacity(keepAlpha) : FDTheme.outline.opacity(0.7))

        return GeometryReader { geo in
            ZStack {
                PhotoAssetImageView(
                    assetId: photo.id,
                    targetSize: CGSize(width: geo.size.width * 2, height: geo.size.height * 2),
                    contentMode: .fill
                )
                .frame(width: geo.size.width, height: geo.size.height)
                .clipped()

                if trashAlpha > 0.08 {
                    FDTheme.dangerRed.opacity(0.22 * trashAlpha)
                    VStack {
                        HStack {
                            Spacer()
                            Text("PAPELERA")
                                .font(.title3.weight(.heavy))
                                .foregroundColor(FDTheme.dangerRed)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 8)
                                .background(FDTheme.dangerRedContainer.opacity(0.92))
                                .overlay(RoundedRectangle(cornerRadius: 12).stroke(FDTheme.dangerRed, lineWidth: 2))
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                        }
                        Spacer()
                    }
                    .padding(20)
                }

                if keepAlpha > 0.08 {
                    FDTheme.successGreen.opacity(0.20 * keepAlpha)
                    VStack {
                        HStack {
                            Text("CONSERVAR")
                                .font(.title3.weight(.heavy))
                                .foregroundColor(FDTheme.successGreen)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 8)
                                .background(FDTheme.successGreenContainer.opacity(0.92))
                                .overlay(RoundedRectangle(cornerRadius: 12).stroke(FDTheme.successGreen, lineWidth: 2))
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                            Spacer()
                        }
                        Spacer()
                    }
                    .padding(20)
                }

                VStack {
                    Spacer()
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(photo.reasonChipLabel(for: viewModel.quickSwipe.category))
                                .font(.caption.weight(.semibold))
                                .foregroundColor(FDTheme.brandPrimary)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(FDTheme.surface.opacity(0.88))
                                .clipShape(RoundedRectangle(cornerRadius: 9))
                            Spacer()
                            Text(FormatUtils.formatBytes(photo.photo.sizeBytes))
                                .font(.subheadline.bold())
                                .foregroundColor(.white)
                        }
                        Text(photo.photo.displayName)
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(.white)
                            .lineLimit(1)
                        Text("\(FormatUtils.formatDate(photo.photo.creationDate)) · \(FormatUtils.formatResolution(width: photo.photo.width, height: photo.photo.height))")
                            .font(.caption)
                            .foregroundColor(FDTheme.textSecondary)
                            .lineLimit(1)
                    }
                    .padding(18)
                    .background(
                        LinearGradient(
                            colors: [Color.clear, Color.black.opacity(0.9)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 26, style: .continuous)
                    .stroke(borderColor, lineWidth: 1.5)
            )
        }
    }

    private func circleButton(
        symbol: String,
        bg: Color,
        fg: Color,
        size: CGFloat,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: size * 0.36, weight: .bold))
                .foregroundColor(fg)
                .frame(width: size, height: size)
                .background(bg)
                .clipShape(Circle())
                .overlay(Circle().stroke(fg.opacity(0.35), lineWidth: 1))
        }
    }
}
