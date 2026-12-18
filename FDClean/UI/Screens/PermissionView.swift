import SwiftUI
import UIKit

struct PermissionView: View {
    let permissionState: LibraryPermissionState
    let onRequestPermission: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Spacer().frame(height: 28)

            ZStack {
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [FDTheme.brandCoral, FDTheme.brandOrange],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 72, height: 72)
                Image(systemName: "photo.stack.fill")
                    .font(.system(size: 32, weight: .semibold))
                    .foregroundColor(.white)
            }

            Spacer().frame(height: 22)

            Text("FD Clean")
                .font(.system(size: 34, weight: .bold))
                .foregroundColor(FDTheme.textPrimary)

            Text("Detecta fotos borrosas, duplicados, capturas viejas y tomas oscuras directamente en tu iPhone.")
                .font(.body)
                .foregroundColor(FDTheme.textSecondary)
                .padding(.top, 6)

            Spacer().frame(height: 28)

            VStack(spacing: 12) {
                featureRow(
                    symbol: "wifi.slash",
                    tint: FDTheme.screenshotsAccent,
                    title: "100% local y sin internet",
                    subtitle: "Ninguna foto sale de tu iPhone ni se sube a servidores."
                )
                featureRow(
                    symbol: "sparkles",
                    tint: FDTheme.duplicatesAccent,
                    title: "Motor ligero en miniaturas",
                    subtitle: "Optimizado para analizar miles de fotos sin agotar la memoria."
                )
                featureRow(
                    symbol: "trash.slash",
                    tint: FDTheme.successGreen,
                    title: "Eliminado recientemente (30 días)",
                    subtitle: "Siempre confirmas primero y iOS guarda respaldo durante 30 días."
                )
            }

            Spacer()

            VStack(spacing: 12) {
                if permissionState == .denied {
                    Text("El acceso a Fotos fue denegado. Puedes habilitarlo desde Ajustes → FD Clean → Fotos.")
                        .font(.footnote)
                        .foregroundColor(FDTheme.textSecondary)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)

                    Button(action: openAppSettings) {
                        Label("Abrir Ajustes del iPhone", systemImage: "gearshape")
                            .font(.headline)
                            .foregroundColor(Color(hex: 0x061B36))
                            .frame(maxWidth: .infinity)
                            .frame(height: 54)
                            .background(FDTheme.brandPrimary)
                            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    }
                } else {
                    Button(action: onRequestPermission) {
                        Text("Permitir acceso a Fotos")
                            .font(.headline)
                            .foregroundColor(Color(hex: 0x061B36))
                            .frame(maxWidth: .infinity)
                            .frame(height: 54)
                            .background(FDTheme.brandPrimary)
                            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    }
                }
            }
            .padding(.bottom, 12)
        }
        .padding(.horizontal, 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(FDTheme.background.ignoresSafeArea())
    }

    private func featureRow(symbol: String, tint: Color, title: String, subtitle: String) -> some View {
        HStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(tint.opacity(0.15))
                    .frame(width: 44, height: 44)
                Image(systemName: symbol)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(tint)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(FDTheme.textPrimary)
                Text(subtitle)
                    .font(.footnote)
                    .foregroundColor(FDTheme.textSecondary)
            }
            Spacer(minLength: 0)
        }
        .padding(15)
        .background(FDTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(FDTheme.outline.opacity(0.55), lineWidth: 1)
        )
    }

    private func openAppSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }
}
