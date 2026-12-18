import SwiftUI

struct SettingsView: View {
    @ObservedObject var viewModel: MainViewModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let s = viewModel.settings

        VStack(spacing: 0) {
            // Header
            HStack(spacing: 12) {
                Button { dismiss() } label: {
                    Image(systemName: "chevron.left")
                        .font(.body.weight(.semibold))
                        .foregroundColor(FDTheme.textPrimary)
                        .frame(width: 40, height: 40)
                        .background(FDTheme.surface)
                        .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text("Configuración")
                        .font(.title3.bold())
                        .foregroundColor(FDTheme.textPrimary)
                    Text("Los cambios se aplican al instante sobre tu escaneo")
                        .font(.caption)
                        .foregroundColor(FDTheme.textSecondary)
                }
                Spacer()
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 12)

            ScrollView {
                VStack(spacing: 14) {
                    // 1. Blur sensitivity
                    sliderCard(
                        title: "Sensibilidad de fotos borrosas",
                        subtitle: "Umbral de varianza del Laplaciano. Valores más altos marcan más fotos como borrosas.",
                        badge: "\(Int(s.blurThreshold)) · \(blurLabel(s.blurThreshold))",
                        accent: FDTheme.blurAccent,
                        value: Binding(
                            get: { Double(s.blurThreshold) },
                            set: { val in
                                var copy = viewModel.settings
                                copy.blurThreshold = Float(val.rounded())
                                viewModel.updateSettings(copy)
                            }
                        ),
                        range: Double(ScanSettings.minBlurThreshold)...Double(ScanSettings.maxBlurThreshold),
                        step: 5
                    )

                    // 2. Old screenshots days
                    sliderCard(
                        title: "Antigüedad de capturas y memes",
                        subtitle: "Marca capturas de pantalla e imágenes de WhatsApp que superen estos días.",
                        badge: "\(s.oldScreenshotDays) días",
                        accent: FDTheme.screenshotsAccent,
                        value: Binding(
                            get: { Double(s.oldScreenshotDays) },
                            set: { val in
                                var copy = viewModel.settings
                                copy.oldScreenshotDays = Int(val.rounded())
                                viewModel.updateSettings(copy)
                            }
                        ),
                        range: Double(ScanSettings.minOldScreenshotDays)...Double(ScanSettings.maxOldScreenshotDays),
                        step: 1
                    )

                    // 3. Duplicate sensitivity
                    sliderCard(
                        title: "Agrupación de duplicados y ráfagas",
                        subtitle: "Distancia perceptual máxima (dHash) para agrupar fotos similares.",
                        badge: "Nivel \(s.duplicateMaxDistance) · \(duplicateLabel(s.duplicateMaxDistance))",
                        accent: FDTheme.duplicatesAccent,
                        value: Binding(
                            get: { Double(s.duplicateMaxDistance) },
                            set: { val in
                                var copy = viewModel.settings
                                copy.duplicateMaxDistance = Int(val.rounded())
                                viewModel.updateSettings(copy)
                            }
                        ),
                        range: Double(ScanSettings.minDuplicateMaxDistance)...Double(ScanSettings.maxDuplicateMaxDistance),
                        step: 1
                    )

                    // 4. Exposure thresholds
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Fotos oscuras y quemadas")
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(FDTheme.textPrimary)
                        Text("Ajusta el brillo promedio mínimo (fotos de bolsillo) y máximo (sobreexpuestas).")
                            .font(.caption)
                            .foregroundColor(FDTheme.textSecondary)

                        HStack {
                            Text("Límite oscuro")
                                .font(.caption.weight(.semibold))
                                .foregroundColor(FDTheme.textPrimary)
                            Spacer()
                            Text("\(Int(s.darkBrightnessThreshold)) / 255")
                                .font(.caption.bold())
                                .foregroundColor(FDTheme.exposureAccent)
                        }
                        Slider(
                            value: Binding(
                                get: { Double(s.darkBrightnessThreshold) },
                                set: { val in
                                    var copy = viewModel.settings
                                    copy.darkBrightnessThreshold = Float(val.rounded())
                                    viewModel.updateSettings(copy)
                                }
                            ),
                            in: 12...55,
                            step: 1
                        )
                        .tint(FDTheme.exposureAccent)

                        HStack {
                            Text("Límite quemado")
                                .font(.caption.weight(.semibold))
                                .foregroundColor(FDTheme.textPrimary)
                            Spacer()
                            Text("\(Int(s.brightBrightnessThreshold)) / 255")
                                .font(.caption.bold())
                                .foregroundColor(FDTheme.exposureAccent)
                        }
                        Slider(
                            value: Binding(
                                get: { Double(s.brightBrightnessThreshold) },
                                set: { val in
                                    var copy = viewModel.settings
                                    copy.brightBrightnessThreshold = Float(val.rounded())
                                    viewModel.updateSettings(copy)
                                }
                            ),
                            in: 210...248,
                            step: 1
                        )
                        .tint(FDTheme.exposureAccent)
                    }
                    .padding(18)
                    .background(FDTheme.surface)
                    .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .stroke(FDTheme.outline.opacity(0.6), lineWidth: 1)
                    )

                    // Reset
                    Button(action: viewModel.resetSettings) {
                        Label("Restaurar valores predeterminados", systemImage: "arrow.counterclockwise")
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(FDTheme.textPrimary)
                            .frame(maxWidth: .infinity)
                            .frame(height: 50)
                            .background(FDTheme.surface)
                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .stroke(FDTheme.outline, lineWidth: 1)
                            )
                    }

                    // Offline Guarantee Card
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: "checkmark.shield.fill")
                            .font(.title3)
                            .foregroundColor(FDTheme.successGreen)
                        VStack(alignment: .leading, spacing: 3) {
                            Text("FD Clean · 100% sin conexión")
                                .font(.subheadline.weight(.semibold))
                                .foregroundColor(FDTheme.textPrimary)
                            Text("Todo el procesamiento ocurre localmente en tu iPhone 11. Nunca se descargan fotos de iCloud ni se envían datos a servidores externos.")
                                .font(.caption)
                                .foregroundColor(FDTheme.textSecondary)
                        }
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(FDTheme.surfaceVariant.opacity(0.7))
                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .stroke(FDTheme.successGreen.opacity(0.28), lineWidth: 1)
                    )
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 10)
            }
        }
        .background(FDTheme.background.ignoresSafeArea())
        .navigationBarHidden(true)
    }

    private func sliderCard(
        title: String,
        subtitle: String,
        badge: String,
        accent: Color,
        value: Binding<Double>,
        range: ClosedRange<Double>,
        step: Double
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundColor(FDTheme.textPrimary)
            Text(subtitle)
                .font(.caption)
                .foregroundColor(FDTheme.textSecondary)
            Text(badge)
                .font(.caption.bold())
                .foregroundColor(accent)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(accent.opacity(0.15))
                .clipShape(RoundedRectangle(cornerRadius: 9))
            Slider(value: value, in: range, step: step)
                .tint(accent)
        }
        .padding(18)
        .background(FDTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(FDTheme.outline.opacity(0.6), lineWidth: 1)
        )
    }

    private func blurLabel(_ value: Float) -> String {
        if value < 80 { return "Suave" }
        if value <= 150 { return "Equilibrado" }
        return "Estricto"
    }

    private func duplicateLabel(_ value: Int) -> String {
        if value <= 4 { return "Muy estricta" }
        if value <= 7 { return "Equilibrada" }
        return "Flexible"
    }
}
