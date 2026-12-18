import Foundation

final class SettingsRepository {
    private let defaults = UserDefaults.standard

    private enum Keys {
        static let blurThreshold = "fd_clean_blur_threshold"
        static let oldScreenshotDays = "fd_clean_old_screenshot_days"
        static let duplicateMaxDistance = "fd_clean_duplicate_max_distance"
        static let darkThreshold = "fd_clean_dark_threshold"
        static let brightThreshold = "fd_clean_bright_threshold"
    }

    func load() -> ScanSettings {
        let blur = defaults.object(forKey: Keys.blurThreshold) as? Float ?? ScanSettings.defaultBlurThreshold
        let days = defaults.object(forKey: Keys.oldScreenshotDays) as? Int ?? ScanSettings.defaultOldScreenshotDays
        let dup = defaults.object(forKey: Keys.duplicateMaxDistance) as? Int ?? ScanSettings.defaultDuplicateMaxDistance
        let dark = defaults.object(forKey: Keys.darkThreshold) as? Float ?? ScanSettings.defaultDarkThreshold
        let bright = defaults.object(forKey: Keys.brightThreshold) as? Float ?? ScanSettings.defaultBrightThreshold
        return ScanSettings(
            blurThreshold: blur,
            oldScreenshotDays: days,
            duplicateMaxDistance: dup,
            darkBrightnessThreshold: dark,
            brightBrightnessThreshold: bright
        )
    }

    func save(_ settings: ScanSettings) {
        defaults.set(settings.blurThreshold, forKey: Keys.blurThreshold)
        defaults.set(settings.oldScreenshotDays, forKey: Keys.oldScreenshotDays)
        defaults.set(settings.duplicateMaxDistance, forKey: Keys.duplicateMaxDistance)
        defaults.set(settings.darkBrightnessThreshold, forKey: Keys.darkThreshold)
        defaults.set(settings.brightBrightnessThreshold, forKey: Keys.brightThreshold)
    }

    func reset() -> ScanSettings {
        let defaultsModel = ScanSettings()
        save(defaultsModel)
        return defaultsModel
    }
}
