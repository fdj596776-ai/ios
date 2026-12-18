import SwiftUI

struct CategoryReviewView: View {
    let category: CleanCategory
    @ObservedObject var viewModel: MainViewModel
    let onOpenQuickSwipe: () -> Void
    @Environment(\.dismiss) private var dismiss

    private let gridColumns = [
        GridItem(.flexible(), spacing: 8),
        GridItem(.flexible(), spacing: 8),
        GridItem(.flexible(), spacing: 8)
    ]

    private let duplicateColumns = [
        GridItem(.flexible(), spacing: 8),
        GridItem(.flexible(), spacing: 8)
    ]

    var body: some View {
        let visual = category.visual
        let summary = viewModel.scanResult.summary(for: category)
        let selectedInCat = viewModel.selectedPhotos(in: category)
        let selectedBytes = selectedInCat.reduce(Int64(0)) { $0 + $1.sizeBytes }
        let hasItems = category == .duplicates
            ? !viewModel.scanResult.duplicateGroups.isEmpty
            : !viewModel.scanResult.photos(for: category).isEmpty

        VStack(spacing: 0) {
            // Custom Top Bar
            VStack(spacing: 10) {
                HStack(spacing: 10) {
                    Button { dismiss() } label: {
                        Image(systemName: "chevron.left")
                            .font(.body.weight(.semibold))
                            .foregroundColor(FDTheme.textPrimary)
                            .frame(width: 40, height: 40)
                            .background(FDTheme.surface)
                            .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        Text(visual.title)
                            .font(.headline)
                            .foregroundColor(FDTheme.textPrimary)
                            .lineLimit(1)
                        Text(
                            hasItems
                                ? "\(summary.itemCount) sugeridas · \(FormatUtils.formatBytes(summary.recoverableBytes))"
                                : "Sin elementos pendientes"
                        )
                        .font(.caption.weight(.medium))
                        .foregroundColor(visual.accent)
                    }

                    Spacer()

                    if hasItems {
                        Button(action: onOpenQuickSwipe) {
                            Label("Deslizar", systemImage: "hand.draw")
                                .font(.caption.bold())
                                .foregroundColor(visual.accent)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .background(visual.container)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                    }
                }

                if hasItems {
                    HStack(spacing: 10) {
                        selectionButton(
                            title: category == .duplicates ? "Seleccionar duplicados" : "Seleccionar todo",
                            symbol: "checklist.checked"
                        ) {
                            viewModel.selectAll(in: category)
                        }
                        selectionButton(
                            title: "Desmarcar todo",
                            symbol: "checklist.unchecked"
                        ) {
                            viewModel.deselectAll(in: category)
                        }
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)

            // Content
            if !hasItems {
                Spacer()
                EmptyStateCard(
                    sfSymbol: "checkmark.circle.fill",
                    iconTint: FDTheme.successGreen,
                    iconContainer: FDTheme.successGreenContainer,
                    title: "Nada que limpiar aquí",
                    description: "No hay fotos en la categoría «\(visual.title)».",
                    actionLabel: "Volver al inicio",
                    onAction: { dismiss() }
                )
                .padding(24)
                Spacer()
            } else if category == .duplicates {
                ScrollView {
                    LazyVStack(spacing: 14) {
                        ForEach(viewModel.scanResult.duplicateGroups) { group in
                            duplicateGroupCard(group: group, accent: visual.accent)
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                }
            } else {
                ScrollView {
                    LazyVGrid(columns: gridColumns, spacing: 8) {
                        ForEach(viewModel.scanResult.photos(for: category)) { item in
                            photoTile(
                                item: item,
                                isSelected: viewModel.selectedPhotoIds.contains(item.id),
                                isBestShot: false,
                                accent: visual.accent
                            )
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                }
            }

            // Sticky bottom Trash bar
            if hasItems {
                HStack(spacing: 14) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(selectedInCat.count) \(selectedInCat.count == 1 ? "seleccionada" : "seleccionadas")")
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(FDTheme.textPrimary)
                        Text(FormatUtils.formatBytes(selectedBytes))
                            .font(.caption.weight(.medium))
                            .foregroundColor(selectedInCat.isEmpty ? FDTheme.textSecondary : FDTheme.dangerRed)
                    }

                    Spacer()

                    Button {
                        viewModel.requestTrashConfirmation(for: category)
                    } label: {
                        Label("Papelera", systemImage: "trash")
                            .font(.subheadline.bold())
                            .foregroundColor(selectedInCat.isEmpty ? FDTheme.textMuted : Color(hex: 0x1A0708))
                            .padding(.horizontal, 22)
                            .frame(height: 50)
                            .background(selectedInCat.isEmpty ? FDTheme.surfaceVariant : FDTheme.dangerRed)
                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                    .disabled(selectedInCat.isEmpty)
                }
                .padding(.horizontal, 18)
                .padding(.top, 12)
                .padding(.bottom, 10)
                .background(
                    FDTheme.surface
                        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                        .ignoresSafeArea(edges: .bottom)
                )
            }
        }
        .background(FDTheme.background.ignoresSafeArea())
        .navigationBarHidden(true)
    }

    private func selectionButton(title: String, symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: symbol)
                    .font(.caption)
                    .foregroundColor(FDTheme.textSecondary)
                Text(title)
                    .font(.caption.weight(.medium))
                    .foregroundColor(FDTheme.textPrimary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 9)
            .background(FDTheme.surface)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(FDTheme.outline.opacity(0.65), lineWidth: 1)
            )
        }
    }

    private func duplicateGroupCard(group: DuplicateGroup, accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Grupo #\(group.groupId) · \(group.photos.count) fotos similares")
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(FDTheme.textPrimary)
                    Text("La más nítida se conserva automáticamente")
                        .font(.caption)
                        .foregroundColor(FDTheme.textSecondary)
                }
                Spacer()
                Text(FormatUtils.formatBytes(group.recoverableBytes))
                    .font(.caption.bold())
                    .foregroundColor(accent)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(accent.opacity(0.16))
                    .clipShape(RoundedRectangle(cornerRadius: 9))
            }

            LazyVGrid(columns: duplicateColumns, spacing: 8) {
                ForEach(group.photos) { photo in
                    photoTile(
                        item: photo,
                        isSelected: viewModel.selectedPhotoIds.contains(photo.id),
                        isBestShot: photo.id == group.bestShotId,
                        accent: accent
                    )
                }
            }
        }
        .padding(14)
        .background(FDTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(accent.opacity(0.32), lineWidth: 1)
        )
    }

    private func photoTile(
        item: AnalyzedPhoto,
        isSelected: Bool,
        isBestShot: Bool,
        accent: Color
    ) -> some View {
        let borderColor: Color = isSelected ? FDTheme.dangerRed : (isBestShot ? FDTheme.bestShotGold : FDTheme.outline.opacity(0.45))

        return ZStack {
            PhotoAssetImageView(
                assetId: item.id,
                targetSize: CGSize(width: 320, height: 320),
                contentMode: .fill
            )
            .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity)
            .clipped()

            if isSelected {
                Color.black.opacity(0.24)
            }

            VStack {
                HStack {
                    Button {
                        viewModel.previewPhoto = item
                    } label: {
                        Image(systemName: "magnifyingglass")
                            .font(.caption.weight(.bold))
                            .foregroundColor(.white)
                            .frame(width: 28, height: 28)
                            .background(Color.black.opacity(0.58))
                            .clipShape(Circle())
                    }

                    Spacer()

                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundColor(isSelected ? FDTheme.dangerRed : .white)
                        .background(Circle().fill(Color.black.opacity(0.45)))
                }
                .padding(6)

                Spacer()

                VStack(alignment: .leading, spacing: 3) {
                    if isBestShot {
                        Label("Mejor toma", systemImage: "star.fill")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(FDTheme.bestShotGold)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(FDTheme.bestShotContainer)
                            .clipShape(RoundedRectangle(cornerRadius: 6))
                    }
                    HStack {
                        Text(FormatUtils.formatBytes(item.photo.sizeBytes))
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundColor(.white)
                        Spacer()
                        Text(item.reasonChipLabel(for: category))
                            .font(.system(size: 10, weight: .medium))
                            .foregroundColor(isBestShot ? FDTheme.bestShotGold : accent)
                            .lineLimit(1)
                    }
                }
                .padding(.horizontal, 7)
                .padding(.vertical, 6)
                .background(
                    LinearGradient(
                        colors: [Color.clear, Color.black.opacity(0.86)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
            }
        }
        .aspectRatio(0.92, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .stroke(borderColor, lineWidth: (isSelected || isBestShot) ? 2 : 1)
        )
        .contentShape(Rectangle())
        .onTapGesture {
            viewModel.toggleSelection(item.id)
        }
    }
}
