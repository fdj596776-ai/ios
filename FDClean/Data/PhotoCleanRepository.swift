import Foundation
import Photos

final class PhotoCleanRepository {
    let libraryDataSource: PhotoLibraryDataSource
    private let analyzer: LocalPhotoAnalyzer
    private let settingsRepository: SettingsRepository

    init(
        libraryDataSource: PhotoLibraryDataSource = PhotoLibraryDataSource(),
        analyzer: LocalPhotoAnalyzer = LocalPhotoAnalyzer(),
        settingsRepository: SettingsRepository = SettingsRepository()
    ) {
        self.libraryDataSource = libraryDataSource
        self.analyzer = analyzer
        self.settingsRepository = settingsRepository
    }

    func loadSettings() -> ScanSettings {
        settingsRepository.load()
    }

    func saveSettings(_ settings: ScanSettings) {
        settingsRepository.save(settings)
    }

    func resetSettings() -> ScanSettings {
        settingsRepository.reset()
    }

    func scanGallery(
        settings: ScanSettings,
        onProgress: @escaping @Sendable (ScanProgress) -> Void
    ) async throws -> ScanResult {
        onProgress(ScanProgress(phase: .readingGallery))
        let entries = await libraryDataSource.fetchAllImages()
        try Task.checkCancellation()
        return try await analyzer.analyze(
            entries: entries,
            settings: settings,
            onProgress: onProgress
        )
    }

    func reclassify(current: ScanResult, settings: ScanSettings) async -> ScanResult {
        guard let scannedAt = current.scannedAt else { return current }
        return await Task.detached(priority: .userInitiated) {
            PhotoClassifier.reclassifyAll(
                existing: current.analyzedPhotos,
                totalGalleryPhotos: current.totalGalleryPhotos,
                unreadableCount: current.unreadableCount,
                settings: settings,
                now: Date(),
                scannedAt: scannedAt
            )
        }.value
    }

    func removePhotos(from current: ScanResult, removedIds: Set<String>) async -> ScanResult {
        let scannedAt = current.scannedAt ?? Date()
        let settings = settingsRepository.load()
        return await Task.detached(priority: .userInitiated) {
            let remaining = current.analyzedPhotos.filter { !removedIds.contains($0.id) }
            return PhotoClassifier.buildScanResult(
                analyzedPhotos: remaining,
                totalGalleryPhotos: max(remaining.count, current.totalGalleryPhotos - removedIds.count),
                unreadableCount: current.unreadableCount,
                settings: settings,
                scannedAt: scannedAt
            )
        }.value
    }

    func moveToRecentlyDeleted(photos: [PhotoItem]) async -> SafeTrashResult {
        await libraryDataSource.moveToRecentlyDeleted(photos: photos)
    }
}
