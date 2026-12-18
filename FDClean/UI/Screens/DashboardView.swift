import SwiftUI
import UIKit

struct DashboardView: View {
    @ObservedObject var viewModel: MainViewModel
    let onOpenCategory: (CleanCategory) -> Void
    let onOpenQuickSwipe: () -> Void
    let onOpenSettings: () -> Void

    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    // Header
                    HStack(alignment: .center) {
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 8) {
                                Text("FD Clean")
                                    .font(.title.bold())
                                    .foregroundColor(FDTheme.textPrimary)
                                HStack(spacing: 4) {
                                    Image(systemName: "wifi.slash")
                                        .font(.caption2.weight(.semibold))
                                        .foregroundColor(FDTheme.successGreen)
                                    Text("Local")
                                        .font(.caption2.weight(.medium))
                                        .foregroundColor(FDTheme.textSecondary)
                                }
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(FDTheme.surfaceVariant)
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                            }
                            Text(
                                viewModel.scanResult.hasBeenScanned
                                    ? "\(viewModel.scanResult.totalGalleryPhotos) fotos analizadas en tu iPhone"
                                    : "Limpieza inteligente y 100% privada"
                            )
                            .font(.footnote)
                            .foregroundColor(FDTheme.textSecondary)
                        }

                        Spacer()

                        Button(action: onOpenSettings) {
                            Image(systemName: "slider.horizontal.3")
                                .font(.body.weight(.semibold))
                                .foregroundColor(FDTheme.textPrimary)
                                .frame(width: 44, height: 44)
                                .background(FDTheme.surface)
                                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                    }

                    // Limited access banner
                    if viewModel.permissionState == .authorizedLimited {
                        HStack(spacing: 12) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Acceso limitado a fotos")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundColor(FDTheme.textPrimary)
                                Text("Habilita «Acceso total» en Ajustes para escanear toda tu fototeca.")
                                    .font(.caption)
                                    .foregroundColor(FDTheme.textSecondary)
                            }
                            Spacer()
                            Button("Ajustes") {
                                if let url = URL(string: UIApplication.openSettingsURLString) {
                                    UIApplication.shared.open(url)
                                }
                            }
                            .font(.footnote.bold())
                            .foregroundColor(FDTheme.brandPrimary)
                        }
                        .padding(14)
                        .background(FDTheme.brandPrimaryContainer.opacity(0.6))
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .stroke(FDTheme.brandPrimary.opacity(0.35), lineWidth: 1)
                        )
                    }

                    // Hero storage / progress card
                    heroCard

                    // Categories header
                    HStack {
                        Text("Categorías detectadas")
                            .font(.headline)
                            .foregroundColor(FDTheme.textPrimary)
                        Spacer()
                        if viewModel.scanResult.hasBeenScanned && viewModel.scanResult.totalCandidateCount > 0 {
                            Text("\(viewModel.scanResult.totalCandidateCount) sugeridas")
                                .font(.caption)
                                .foregroundColor(FDTheme.textSecondary)
                        }
                    }
                    .padding(.top, 4)

                    // 2x2 color-coded cards
                    LazyVGrid(columns: columns, spacing: 12) {
                        ForEach(CleanCategory.allCases) { category in
                            categoryCard(
                                summary: viewModel.scanResult.summary(for: category),
                                scanned: viewModel.scanResult.hasBeenScanned
                            ) {
                                onOpenCategory(category)
                            }
                        }
                    }

                    // Spotless / empty state
                    if viewModel.scanResult.hasBeenScanned &&
                        !viewModel.isScanning &&
                        viewModel.scanResult.totalCandidateCount == 0 {
                        EmptyStateCard(
                            sfSymbol: viewModel.scanResult.totalGalleryPhotos == 0 ? "photo.on.rectangle" : "checkmark.circle.fill",
                            iconTint: FDTheme.successGreen,
                            iconContainer: FDTheme.successGreenContainer,
                            title: viewModel.scanResult.totalGalleryPhotos == 0
                                ? "No encontramos fotos locales"
                                : "¡Tu fototeca está impecable!",
                            description: viewModel.scanResult.totalGalleryPhotos == 0
                                ? "Cuando tengas fotos guardadas en tu iPhone podrás analizarlas aquí sin conexión."
                                : "No se detectaron fotos borrosas, duplicadas, oscuras ni capturas viejas con los umbrales actuales.",
                            actionLabel: viewModel.scanResult.totalGalleryPhotos > 0 ? "Ajustar sensibilidad" : nil,
                            onAction: viewModel.scanResult.totalGalleryPhotos > 0 ? onOpenSettings : nil
                        )
                    }
                }
                .padding(.horizontal, 18)
                .padding(.top, 12)
                .padding(.bottom, 20)
            }

            // Bottom ergonomic thumb-zone dock for iPhone 11
            bottomDock
        }
        .background(FDTheme.background.ignoresSafeArea())
        .navigationBarHidden(true)
    }

    private var heroCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            if viewModel.isScanning {
                HStack {
                    Text(phaseTitle(viewModel.scanProgress.phase))
                        .font(.headline)
                        .foregroundColor(FDTheme.textPrimary)
                    Spacer()
                    Text("\(Int(viewModel.scanProgress.fraction * 100))%")
                        .font(.subheadline.bold())
                        .foregroundColor(FDTheme.brandPrimary)
                }

                ProgressView(value: viewModel.scanProgress.fraction)
                    .tint(FDTheme.brandPrimary)
                    .scaleEffect(x: 1, y: 1.6, anchor: .center)

                Text(
                    viewModel.scanProgress.totalCount > 0
                        ? "\(viewModel.scanProgress.processedCount) de \(viewModel.scanProgress.totalCount) fotos procesadas en tu iPhone"
                        : "Consultando índice local de PhotoKit..."
                )
                .font(.footnote)
                .foregroundColor(FDTheme.textSecondary)
            } else if viewModel.scanResult.hasBeenScanned {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Espacio recuperable")
                        .font(.subheadline.weight(.medium))
                        .foregroundColor(FDTheme.textSecondary)
                    Text(
                        viewModel.scanResult.totalRecoverableBytes > 0
                            ? "\(FormatUtils.formatBytes(viewModel.scanResult.totalRecoverableBytes)) para liberar"
                            : "0 MB pendientes"
                    )
                    .font(.system(size: 30, weight: .bold))
                    .foregroundColor(
                        viewModel.scanResult.totalRecoverableBytes > 0
                            ? FDTheme.textPrimary
                            : FDTheme.successGreen
                    )
                    .minimumScaleFactor(0.8)
                    .lineLimit(1)
                }

                if viewModel.scanResult.totalCandidateCount > 0 {
                    HStack(spacing: 10) {
                        Button(action: onOpenQuickSwipe) {
                            Label("Revisión rápida", systemImage: "hand.draw")
                                .font(.footnote.weight(.semibold))
                                .foregroundColor(FDTheme.textPrimary)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 10)
                                .background(FDTheme.brandPrimaryContainer)
                                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                                        .stroke(FDTheme.brandPrimary.opacity(0.45), lineWidth: 1)
                                )
                        }

                        if !viewModel.selectedPhotoIds.isEmpty {
                            Text("\(viewModel.selectedPhotoIds.count) preseleccionadas")
                                .font(.caption.weight(.medium))
                                .foregroundColor(FDTheme.textSecondary)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 10)
                                .background(FDTheme.surfaceVariant)
                                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                    }
                }
            } else {
                HStack(spacing: 10) {
                    Image(systemName: "sparkle.magnifyingglass")
                        .font(.title2)
                        .foregroundColor(FDTheme.brandPrimary)
                    Text("Listo para analizar")
                        .font(.title3.bold())
                        .foregroundColor(FDTheme.textPrimary)
                }
                Text("Toca el botón inferior para buscar fotos borrosas, duplicados, capturas viejas y tomas oscuras.")
                    .font(.footnote)
                    .foregroundColor(FDTheme.textSecondary)
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            LinearGradient(
                colors: [
                    FDTheme.brandPrimaryContainer.opacity(0.45),
                    FDTheme.surface,
                    Color(hex: 0x1A172B).opacity(0.75)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .stroke(FDTheme.outline.opacity(0.7), lineWidth: 1)
        )
    }

    private func categoryCard(
        summary: CategorySummary,
        scanned: Bool,
        action: @escaping () -> Void
    ) -> some View {
        let visual = summary.category.visual
        let hasItems = summary.itemCount > 0

        return Button(action: action) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    ZStack {
                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                            .fill(visual.container)
                            .frame(width: 42, height: 42)
                        Image(systemName: visual.sfSymbol)
                            .font(.system(size: 19, weight: .semibold))
                            .foregroundColor(visual.accent)
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundColor(FDTheme.textMuted)
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text(visual.shortTitle)
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(FDTheme.textPrimary)
                        .lineLimit(1)
                    Text(
                        !scanned
                            ? visual.subtitle
                            : (summary.category == .duplicates && summary.groupCount > 0
                                ? "\(summary.groupCount) grupos · \(summary.itemCount) extras"
                                : "\(summary.itemCount) \(summary.itemCount == 1 ? "foto" : "fotos")")
                    )
                    .font(.caption)
                    .foregroundColor(FDTheme.textSecondary)
                    .lineLimit(1)
                }

                Text(
                    !scanned
                        ? "Sin escanear"
                        : (hasItems ? FormatUtils.formatBytes(summary.recoverableBytes) : "Limpio")
                )
                .font(.caption.bold())
                .foregroundColor(hasItems ? visual.accent : FDTheme.textMuted)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(hasItems ? visual.container : FDTheme.surfaceVariant)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
            .padding(15)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(FDTheme.surface)
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .stroke(
                        hasItems ? visual.accent.opacity(0.4) : FDTheme.outline.opacity(0.55),
                        lineWidth: 1
                    )
            )
        }
        .buttonStyle(.plain)
    }

    private var bottomDock: some View {
        VStack(spacing: 10) {
            if viewModel.isScanning {
                Button(action: viewModel.cancelScan) {
                    Label("Cancelar escaneo", systemImage: "xmark")
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(FDTheme.textPrimary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .background(FDTheme.surfaceVariant)
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                }
            } else {
                if !viewModel.selectedPhotoIds.isEmpty && viewModel.scanResult.hasBeenScanned {
                    Button(action: viewModel.requestTrashConfirmationForAllSelected) {
                        Label(
                            "Enviar \(viewModel.selectedPhotoIds.count) seleccionadas (\(FormatUtils.formatBytes(viewModel.selectedTotalBytes)))",
                            systemImage: "trash"
                        )
                        .font(.subheadline.bold())
                        .foregroundColor(Color(hex: 0x1A0708))
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .background(FDTheme.dangerRed)
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    }
                }

                Button(action: viewModel.startGalleryScan) {
                    Label(
                        viewModel.scanResult.hasBeenScanned ? "Re-escanear galería" : "Escanear galería ahora",
                        systemImage: viewModel.scanResult.hasBeenScanned ? "arrow.clockwise" : "sparkle.magnifyingglass"
                    )
                    .font(.headline)
                    .foregroundColor(viewModel.selectedPhotoIds.isEmpty ? Color(hex: 0x061B36) : FDTheme.textPrimary)
                    .frame(maxWidth: .infinity)
                    .frame(height: 54)
                    .background(viewModel.selectedPhotoIds.isEmpty ? FDTheme.brandPrimary : FDTheme.surfaceVariant)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                }
            }
        }
        .padding(.horizontal, 18)
        .padding(.top, 12)
        .padding(.bottom, 10)
        .background(
            FDTheme.surface
                .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
                .ignoresSafeArea(edges: .bottom)
        )
    }

    private func phaseTitle(_ phase: ScanPhase) -> String {
        switch phase {
        case .readingGallery: return "Leyendo fototeca..."
        case .analyzingImages: return "Analizando miniaturas..."
        case .groupingDuplicates: return "Agrupando duplicados..."
        default: return "Escaneando..."
        }
    }
}
