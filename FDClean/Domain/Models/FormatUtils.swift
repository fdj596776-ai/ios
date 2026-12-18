import Foundation

enum FormatUtils {
    private static let dateFormatter: DateFormatter = {
        let df = DateFormatter()
        df.locale = Locale(identifier: "es")
        df.dateFormat = "dd MMM yyyy · HH:mm"
        return df
    }()

    static func formatBytes(_ bytes: Int64) -> String {
        let safe = max(0, bytes)
        if safe < 1024 { return "\(safe) B" }
        let kb = Double(safe) / 1024.0
        if kb < 1024.0 { return String(format: "%.0f KB", kb) }
        let mb = kb / 1024.0
        if mb < 1024.0 {
            return mb >= 100.0 ? String(format: "%.0f MB", mb) : String(format: "%.1f MB", mb)
        }
        let gb = mb / 1024.0
        return String(format: "%.2f GB", gb)
    }

    static func formatDate(_ date: Date?) -> String {
        guard let date else { return "Fecha desconocida" }
        return dateFormatter.string(from: date)
    }

    static func formatAgeDays(_ ageDays: Int) -> String {
        let d = abs(ageDays)
        switch d {
        case 0: return "Hoy"
        case 1: return "Hace 1 día"
        case 2..<30: return "Hace \(d) días"
        case 30..<365:
            let months = d / 30
            return months == 1 ? "Hace 1 mes" : "Hace \(months) meses"
        default:
            let years = d / 365
            return years == 1 ? "Hace 1 año" : "Hace \(years) años"
        }
    }

    static func formatResolution(width: Int, height: Int) -> String {
        guard width > 0 && height > 0 else { return "Resolución desconocida" }
        return "\(width) × \(height)"
    }
}
