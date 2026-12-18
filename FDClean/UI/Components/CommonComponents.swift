import Photos
import SwiftUI
import UIKit

struct CategoryVisual {
    let title: String
    let shortTitle: String
    let subtitle: String
    let sfSymbol: String
    let accent: Color
    let container: Color
}

extension CleanCategory {
    var visual: CategoryVisual {
        switch self {
        case .blurry:
            return CategoryVisual(
                title: "Fotos borrosas",
                shortTitle: "Borrosas",
                subtitle: "Movidas o desenfocadas",
                sfSymbol: "aqi.medium",
                accent: FDTheme.blurAccent,
                container: FDTheme.blurContainer
            )
        case .duplicates:
            return CategoryVisual(
                title: "Duplicados y ráfagas",
                shortTitle: "Duplicados",
                subtitle: "Agrupadas con mejor toma",
                sfSymbol: "square.on.square",
                accent: FDTheme.duplicatesAccent,
                container: FDTheme.duplicatesContainer
            )
        case .oldScreenshots:
            return CategoryVisual(
                title: "Capturas y memes",
                shortTitle: "Capturas viejas",
                subtitle: "Capturas y WhatsApp",
                sfSymbol: "rectangle.dashed",
                accent: FDTheme.screenshotsAccent,
                container: FDTheme.screenshotsContainer
            )
        case .exposure:
            return CategoryVisual(
                title: "Oscuras o quemadas",
                shortTitle: "Oscuras / Quemadas",
                subtitle: "Bolsillo o sobreexpuestas",
                sfSymbol: "sun.max.trianglebadge.exclamationmark",
                accent: FDTheme.exposureAccent,
                container: FDTheme.exposureContainer
            )
        }
    }
}

extension AnalyzedPhoto {
    func reasonChipLabel(for category: CleanCategory? = nil) -> String {
        switch category {
        case .blurry:
            return "Nitidez \(Int(sharpnessScore))"
        case .oldScreenshots:
            return FormatUtils.formatAgeDays(ageDays)
        case .exposure:
            switch exposureIssue {
            case .tooDark: return "Muy oscura"
            case .overexposed: return "Quemada"
            case .none: return "Brillo \(Int(averageBrightness))"
            }
        case .duplicates:
            return "Nitidez \(Int(sharpnessScore))"
        case nil:
            if exposureIssue == .tooDark { return "Muy oscura" }
            if exposureIssue == .overexposed { return "Quemada" }
            if isBlurry { return "Borrosa · \(Int(sharpnessScore))" }
            if isOldScreenshotOrMeme { return "Captura · \(FormatUtils.formatAgeDays(ageDays))" }
            return "Similar · Nitidez \(Int(sharpnessScore))"
        }
    }
}

/// Efficient, 100% local PhotoKit image loader for thumbnails and full-resolution previews.
struct PhotoAssetImageView: View {
    let assetId: String
    let targetSize: CGSize
    var contentMode: ContentMode = .fill

    @State private var uiImage: UIImage? = nil

    var body: some View {
        Group {
            if let uiImage {
                Image(uiImage: uiImage)
                    .resizable()
                    .aspectRatio(contentMode: contentMode)
            } else {
                ZStack {
                    FDTheme.surfaceVariant
                    Image(systemName: "photo")
                        .foregroundColor(FDTheme.textMuted)
                }
            }
        }
        .task(id: assetId) {
            await loadImage()
        }
    }

    private func loadImage() async {
        let fetched = PHAsset.fetchAssets(withLocalIdentifiers: [assetId], options: nil)
        guard let asset = fetched.firstObject else { return }

        let options = PHImageRequestOptions()
        options.deliveryMode = .opportunistic
        options.resizeMode = .fast
        options.isNetworkAccessAllowed = false

        let requestMode: PHImageContentMode = (contentMode == .fill) ? .aspectFill : .aspectFit

        PHImageManager.default().requestImage(
            for: asset,
            targetSize: targetSize,
            contentMode: requestMode,
            options: options
        ) { image, _ in
            if let image {
                Task { @MainActor in
                    self.uiImage = image
                }
            }
        }
    }
}

struct EmptyStateCard: View {
    let sfSymbol: String
    let iconTint: Color
    let iconContainer: Color
    let title: String
    let description: String
    var actionLabel: String? = nil
    var onAction: (() -> Void)? = nil

    var body: some View {
        VStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(iconContainer)
                    .frame(width: 64, height: 64)
                Image(systemName: sfSymbol)
                    .font(.system(size: 28, weight: .semibold))
                    .foregroundColor(iconTint)
            }

            Text(title)
                .font(.title3.bold())
                .foregroundColor(FDTheme.textPrimary)
                .multilineTextAlignment(.center)

            Text(description)
                .font(.subheadline)
                .foregroundColor(FDTheme.textSecondary)
                .multilineTextAlignment(.center)

            if let actionLabel, let onAction {
                Button(action: onAction) {
                    Text(actionLabel)
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(Color(hex: 0x061B36))
                        .padding(.horizontal, 22)
                        .padding(.vertical, 12)
                        .background(FDTheme.brandPrimary)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .padding(.top, 4)
            }
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 30)
        .frame(maxWidth: .infinity)
        .background(FDTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(FDTheme.outline.opacity(0.6), lineWidth: 1)
        )
    }
}

struct SafeTrashConfirmationSheet: View {
    let photos: [PhotoItem]
    let onConfirm: () -> Unit
    let onCancel: () -> Unit

    private var totalBytes: Int64 {
        photos.reduce(0) { $0 + $1.sizeBytes }
    }

    var body: some View {
        let countText = photos.count == 1 ? "1 foto" : "\(photos.count) fotos"
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 14) {
                ZStack {
                    Circle()
                        .fill(FDTheme.dangerRedContainer)
                        .frame(width: 48, height: 48)
                    Image(systemName: "trash")
                        .font(.title3.weight(.semibold))
                        .foregroundColor(FDTheme.dangerRed)
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text("¿Enviar \(countText) a Eliminado recientemente?")
                        .font(.headline)
                        .foregroundColor(FDTheme.textPrimary)
                    Text("Liberarás aprox. \(FormatUtils.formatBytes(totalBytes))")
                        .font(.subheadline)
                        .foregroundColor(FDTheme.textSecondary)
                }
            }

            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "checkmark.shield.fill")
                    .foregroundColor(FDTheme.successGreen)
                    .font(.title3)
                Text("Eliminación segura: iOS te pedirá confirmación del sistema y conservará estas fotos en «Eliminado recientemente» durante 30 días.")
                    .font(.footnote)
                    .foregroundColor(FDTheme.textSecondary)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(FDTheme.surfaceVariant)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

            HStack(spacing: 12) {
                Button(action: onCancel) {
                    Text("Cancelar")
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(FDTheme.textPrimary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .background(FDTheme.surfaceVariant)
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                }

                Button(action: onConfirm) {
                    Label("Mover a papelera", systemImage: "trash")
                        .font(.subheadline.bold())
                        .foregroundColor(Color(hex: 0x1A0708))
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .background(FDTheme.dangerRed)
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
            }
        }
        .padding(22)
        .frame(maxWidth: .infinity)
        .background(FDTheme.surface)
        .presentationDetents([.height(310)])
        .presentationDragIndicator(.visible)
    }
}

struct CleanupSummarySheet: View {
    let summary: CleanupSummary
    let onDismiss: () -> Unit

    var body: some View {
        let countText = summary.trashedCount == 1 ? "1 foto" : "\(summary.trashedCount) fotos"
        VStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(FDTheme.successGreenContainer)
                    .frame(width: 64, height: 64)
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 36))
                    .foregroundColor(FDTheme.successGreen)
            }

            Text("¡\(FormatUtils.formatBytes(summary.freedBytes)) liberados!")
                .font(.title2.bold())
                .foregroundColor(FDTheme.textPrimary)

            Text("Se enviaron \(countText) al álbum «Eliminado recientemente» de tu iPhone. Permanecerán respaldadas 30 días.")
                .font(.subheadline)
                .foregroundColor(FDTheme.textSecondary)
                .multilineTextAlignment(.center)

            Button(action: onDismiss) {
                Text("Listo")
                    .font(.headline)
                    .foregroundColor(Color(hex: 0x042016))
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .background(FDTheme.successGreen)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .padding(.top, 6)
        }
        .padding(24)
        .frame(maxWidth: .infinity)
        .background(FDTheme.surface)
        .presentationDetents([.height(310)])
        .presentationDragIndicator(.visible)
    }
}
