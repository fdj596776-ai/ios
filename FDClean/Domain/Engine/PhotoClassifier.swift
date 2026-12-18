import Foundation

enum PhotoClassifier {

    private static let secondsPerDay: TimeInterval = 86_400

    static func classify(
        photo: PhotoItem,
        metrics: ImageMetrics.RawImageMetrics,
        settings: ScanSettings,
        now: Date
    ) -> AnalyzedPhoto {
        let exposure = classifyExposure(metrics.brightness, settings: settings)
        let isBlurry = metrics.sharpnessScore < settings.blurThreshold
        let ageDays = computeAgeDays(creationDate: photo.creationDate, now: now)
        let isOldScreenshot = (photo.isScreenshot || photo.isWhatsApp) && ageDays >= settings.oldScreenshotDays

        return AnalyzedPhoto(
            photo: photo,
            sharpnessScore: metrics.sharpnessScore,
            averageBrightness: metrics.brightness.averageBrightness,
            darkPixelRatio: metrics.brightness.darkPixelRatio,
            brightPixelRatio: metrics.brightness.brightPixelRatio,
            brightnessStdDev: metrics.brightness.stdDev,
            dHash: metrics.dHash,
            isBlurry: isBlurry,
            exposureIssue: exposure,
            isOldScreenshotOrMeme: isOldScreenshot,
            ageDays: ageDays
        )
    }

    static func reclassifyAll(
        existing: [AnalyzedPhoto],
        totalGalleryPhotos: Int,
        unreadableCount: Int,
        settings: ScanSettings,
        now: Date,
        scannedAt: Date
    ) -> ScanResult {
        let updated = existing.map { item -> AnalyzedPhoto in
            let brightness = ImageMetrics.BrightnessStats(
                averageBrightness: item.averageBrightness,
                darkPixelRatio: item.darkPixelRatio,
                brightPixelRatio: item.brightPixelRatio,
                stdDev: item.brightnessStdDev
            )
            let ageDays = computeAgeDays(creationDate: item.photo.creationDate, now: now)
            return AnalyzedPhoto(
                photo: item.photo,
                sharpnessScore: item.sharpnessScore,
                averageBrightness: item.averageBrightness,
                darkPixelRatio: item.darkPixelRatio,
                brightPixelRatio: item.brightPixelRatio,
                brightnessStdDev: item.brightnessStdDev,
                dHash: item.dHash,
                isBlurry: item.sharpnessScore < settings.blurThreshold,
                exposureIssue: classifyExposure(brightness, settings: settings),
                isOldScreenshotOrMeme: (item.photo.isScreenshot || item.photo.isWhatsApp) && ageDays >= settings.oldScreenshotDays,
                ageDays: ageDays
            )
        }
        return buildScanResult(
            analyzedPhotos: updated,
            totalGalleryPhotos: totalGalleryPhotos,
            unreadableCount: unreadableCount,
            settings: settings,
            scannedAt: scannedAt
        )
    }

    static func buildScanResult(
        analyzedPhotos: [AnalyzedPhoto],
        totalGalleryPhotos: Int,
        unreadableCount: Int,
        settings: ScanSettings,
        scannedAt: Date
    ) -> ScanResult {
        let blurry = analyzedPhotos
            .filter { $0.isBlurry && $0.exposureIssue == .none }
            .sorted { $0.sharpnessScore < $1.sharpnessScore }

        let duplicateGroups = DuplicateClusterer.findDuplicateGroups(
            photos: analyzedPhotos,
            maxHammingDistance: settings.duplicateMaxDistance
        )

        let oldScreenshots = analyzedPhotos
            .filter { $0.isOldScreenshotOrMeme }
            .sorted { $0.ageDays > $1.ageDays }

        let exposure = analyzedPhotos
            .filter { $0.exposureIssue != .none }
            .sorted { $0.photo.sizeBytes > $1.photo.sizeBytes }

        return ScanResult(
            totalGalleryPhotos: totalGalleryPhotos,
            analyzedPhotos: analyzedPhotos,
            blurryPhotos: blurry,
            duplicateGroups: duplicateGroups,
            oldScreenshotPhotos: oldScreenshots,
            exposurePhotos: exposure,
            unreadableCount: unreadableCount,
            scannedAt: scannedAt
        )
    }

    static func classifyExposure(
        _ brightness: ImageMetrics.BrightnessStats,
        settings: ScanSettings
    ) -> ExposureIssue {
        let isTooDark = brightness.averageBrightness <= settings.darkBrightnessThreshold ||
            (brightness.averageBrightness <= settings.darkBrightnessThreshold + 10.0 &&
             brightness.darkPixelRatio >= 0.88)
        if isTooDark { return .tooDark }

        let isOverexposed = brightness.averageBrightness >= settings.brightBrightnessThreshold ||
            (brightness.averageBrightness >= settings.brightBrightnessThreshold - 10.0 &&
             brightness.brightPixelRatio >= 0.85)
        if isOverexposed { return .overexposed }

        return .none
    }

    static func computeAgeDays(creationDate: Date?, now: Date) -> Int {
        guard let creationDate, now > creationDate else { return 0 }
        return Int(now.timeIntervalSince(creationDate) / secondsPerDay)
    }
}
