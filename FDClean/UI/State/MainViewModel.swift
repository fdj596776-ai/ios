import Foundation
import SwiftUI

struct SwipeDecision: Equatable {
    let photoId: String
    let sentToTrash: Bool
}

struct QuickSwipeState: Equatable {
    var category: CleanCategory? = nil
    var queue: [AnalyzedPhoto] = []
    var currentIndex: Int = 0
    var stagedTrashIds: Set<String> = []
    var keptIds: Set<String> = []
    var history: [SwipeDecision] = []

    var currentPhoto: AnalyzedPhoto? {
        guard currentIndex >= 0 && currentIndex < queue.count else { return nil }
        return queue[currentIndex]
    }

    var nextPhoto: AnalyzedPhoto? {
        let next = currentIndex + 1
        guard next >= 0 && next < queue.count else { return nil }
        return queue[next]
    }

    var stagedTrashPhotos: [PhotoItem] {
        queue.filter { stagedTrashIds.contains($0.id) }.map(\.photo)
    }

    var stagedTrashBytes: Int64 {
        stagedTrashPhotos.reduce(0) { $0 + $1.sizeBytes }
    }
}

@MainActor
final class MainViewModel: ObservableObject {

    private let repository: PhotoCleanRepository

    @Published var permissionState: LibraryPermissionState = .notDetermined
    @Published var isRequestingPermission: Bool = false
    @Published var scanProgress: ScanProgress = ScanProgress()
    @Published var scanResult: ScanResult = ScanResult()
    @Published var settings: ScanSettings
    @Published var selectedPhotoIds: Set<String> = []
    @Published var previewPhoto: AnalyzedPhoto? = nil
    @Published var quickSwipe: QuickSwipeState = QuickSwipeState()
    @Published var pendingConfirmationPhotos: [PhotoItem]? = nil
    @Published var cleanupSummary: CleanupSummary? = nil
    @Published var toastMessage: String? = nil

    private var scanTask: Task<Void, Never>?
    private var reclassifyTask: Task<Void, Never>?

    var isScanning: Bool {
        scanProgress.phase == .readingGallery ||
            scanProgress.phase == .analyzingImages ||
            scanProgress.phase == .groupingDuplicates
    }

    var hasLibraryAccess: Bool {
        permissionState == .authorizedFull || permissionState == .authorizedLimited
    }

    var selectedPhotos: [PhotoItem] {
        guard !selectedPhotoIds.isEmpty else { return [] }
        let map = Dictionary(uniqueKeysWithValues: scanResult.analyzedPhotos.map { ($0.id, $0.photo) })
        return selectedPhotoIds.compactMap { map[$0] }
    }

    var selectedTotalBytes: Int64 {
        selectedPhotos.reduce(0) { $0 + $1.sizeBytes }
    }

    var bestShotIds: Set<String> {
        Set(scanResult.duplicateGroups.map(\.bestShotId))
    }

    init(repository: PhotoCleanRepository = PhotoCleanRepository()) {
        self.repository = repository
        self.settings = repository.loadSettings()
        // Defer PhotoKit status check until .onAppear so PhotoKit isn't touched before UIWindowScene is active
    }

    func refreshPermissionStatus() {
        let previous = permissionState
        let current = repository.libraryDataSource.currentPermissionState()
        permissionState = current
        if (current == .authorizedFull || current == .authorizedLimited) &&
            (previous != .authorizedFull && previous != .authorizedLimited) &&
            !scanResult.hasBeenScanned && !isScanning {
            startGalleryScan()
        }
    }

    func requestPhotoPermission() {
        let current = repository.libraryDataSource.currentPermissionState()
        if current == .authorizedFull || current == .authorizedLimited {
            permissionState = current
            if !scanResult.hasBeenScanned && !isScanning {
                startGalleryScan()
            }
            return
        }
        if current == .denied || current == .restricted {
            permissionState = current
            showToast("Habilita el permiso de Fotos en Ajustes → FD Clean.")
            return
        }

        isRequestingPermission = true

        // Safety watchdog: never leave the button stuck forever if iOS suppresses the prompt
        Task { [weak self] in
            try? await Task.sleep(nanoseconds: 6_000_000_000)
            guard let self, self.isRequestingPermission else { return }
            let latest = self.repository.libraryDataSource.currentPermissionState()
            self.isRequestingPermission = false
            self.permissionState = latest
            if latest == .authorizedFull || latest == .authorizedLimited {
                if !self.scanResult.hasBeenScanned && !self.isScanning {
                    self.startGalleryScan()
                }
            } else {
                let hasPlistKey = Bundle.main.object(forInfoDictionaryKey: "NSPhotoLibraryUsageDescription") != nil
                self.showToast(
                    hasPlistKey
                        ? "iOS no respondió (\(latest.statusLabel)). Toca «Abrir Ajustes» o reinicia el iPhone."
                        : "Falta clave de privacidad en Info.plist."
                )
            }
        }

        repository.libraryDataSource.requestPermission { [weak self] status in
            Task { @MainActor in
                guard let self else { return }
                self.isRequestingPermission = false
                self.permissionState = status
                if status == .authorizedFull || status == .authorizedLimited {
                    if !self.scanResult.hasBeenScanned && !self.isScanning {
                        self.startGalleryScan()
                    }
                } else if status == .denied || status == .restricted {
                    self.showToast("Permiso denegado. Actívalo en Ajustes → FD Clean → Fotos.")
                }
            }
        }
    }

    func startGalleryScan() {
        guard hasLibraryAccess else {
            showToast("Concede acceso a tus fotos para iniciar el escaneo.")
            return
        }

        scanTask?.cancel()
        let activeSettings = settings
        scanTask = Task {
            scanProgress = ScanProgress(phase: .readingGallery)
            do {
                let result = try await repository.scanGallery(settings: activeSettings) { progress in
                    Task { @MainActor in
                        self.scanProgress = progress
                    }
                }
                let preselected = defaultPreselectedIds(result)
                self.scanResult = result
                self.selectedPhotoIds = preselected
                self.scanProgress = ScanProgress(
                    phase: .completed,
                    processedCount: result.totalGalleryPhotos,
                    totalCount: result.totalGalleryPhotos,
                    failedThumbnails: result.unreadableCount
                )
            } catch is CancellationError {
                self.scanProgress = ScanProgress(phase: .idle)
                self.showToast("Escaneo cancelado.")
            } catch {
                self.scanProgress = ScanProgress(phase: .error)
                self.showToast("Error al analizar la fototeca: \(error.localizedDescription)")
            }
        }
    }

    func cancelScan() {
        scanTask?.cancel()
    }

    // MARK: - Selection

    func selectedPhotos(in category: CleanCategory) -> [PhotoItem] {
        var seen = Set<String>()
        return scanResult.photos(for: category).compactMap { item in
            guard selectedPhotoIds.contains(item.id), seen.insert(item.id).inserted else { return nil }
            return item.photo
        }
    }

    func toggleSelection(_ photoId: String) {
        if selectedPhotoIds.contains(photoId) {
            selectedPhotoIds.remove(photoId)
        } else {
            selectedPhotoIds.insert(photoId)
        }
    }

    func selectAll(in category: CleanCategory) {
        let ids: [String]
        if category == .duplicates {
            ids = scanResult.duplicateGroups.flatMap(\.redundantPhotos).map(\.id)
        } else {
            ids = scanResult.photos(for: category).map(\.id)
        }
        selectedPhotoIds.formUnion(ids)
    }

    func deselectAll(in category: CleanCategory) {
        let ids = Set(scanResult.photos(for: category).map(\.id))
        selectedPhotoIds.subtract(ids)
    }

    // MARK: - Quick Swipe Mode

    @discardableResult
    func prepareQuickSwipe(category: CleanCategory?) -> Bool {
        let queue: [AnalyzedPhoto]
        if let category {
            if category == .duplicates {
                queue = scanResult.duplicateGroups.flatMap(\.redundantPhotos)
            } else {
                queue = scanResult.photos(for: category)
            }
        } else {
            queue = scanResult.uniqueCandidatePhotos
        }

        var seen = Set<String>()
        let uniqueQueue = queue.filter { seen.insert($0.id).inserted }
        guard !uniqueQueue.isEmpty else {
            showToast("No hay fotos pendientes para revisar en modo rápido.")
            return false
        }

        quickSwipe = QuickSwipeState(
            category: category,
            queue: uniqueQueue,
            currentIndex: 0,
            stagedTrashIds: [],
            keptIds: [],
            history: []
        )
        return true
    }

    func swipeCurrentPhoto(sendToTrash: Bool) {
        guard let current = quickSwipe.currentPhoto else { return }
        if sendToTrash {
            quickSwipe.stagedTrashIds.insert(current.id)
            quickSwipe.keptIds.remove(current.id)
        } else {
            quickSwipe.keptIds.insert(current.id)
            quickSwipe.stagedTrashIds.remove(current.id)
        }
        quickSwipe.history.append(SwipeDecision(photoId: current.id, sentToTrash: sendToTrash))
        quickSwipe.currentIndex = min(quickSwipe.queue.count, quickSwipe.currentIndex + 1)
    }

    func undoLastSwipe() {
        guard let last = quickSwipe.history.popLast() else { return }
        quickSwipe.stagedTrashIds.remove(last.photoId)
        quickSwipe.keptIds.remove(last.photoId)
        quickSwipe.currentIndex = max(0, quickSwipe.currentIndex - 1)
    }

    // MARK: - Safe Deletion (iOS Recently Deleted — 30 days)

    func requestTrashConfirmation(for category: CleanCategory) {
        requestTrashConfirmation(photos: selectedPhotos(in: category))
    }

    func requestTrashConfirmationForAllSelected() {
        requestTrashConfirmation(photos: selectedPhotos)
    }

    func requestTrashConfirmationForQuickSwipe() {
        requestTrashConfirmation(photos: quickSwipe.stagedTrashPhotos)
    }

    private func requestTrashConfirmation(photos: [PhotoItem]) {
        guard !photos.isEmpty else {
            showToast("Selecciona al menos una foto para enviar a la papelera.")
            return
        }
        pendingConfirmationPhotos = photos
    }

    func confirmMoveToRecentlyDeleted() {
        guard let photos = pendingConfirmationPhotos else { return }
        pendingConfirmationPhotos = nil

        Task {
            let result = await repository.moveToRecentlyDeleted(photos: photos)
            switch result {
            case .movedToRecentlyDeleted(let deletedIds, let freedBytes):
                let updated = await repository.removePhotos(from: scanResult, removedIds: deletedIds)
                scanResult = updated
                selectedPhotoIds.subtract(deletedIds)
                if let currentPreview = previewPhoto, deletedIds.contains(currentPreview.id) {
                    previewPhoto = nil
                }
                quickSwipe.queue.removeAll { deletedIds.contains($0.id) }
                quickSwipe.currentIndex = min(quickSwipe.currentIndex, quickSwipe.queue.count)
                quickSwipe.stagedTrashIds.subtract(deletedIds)
                quickSwipe.keptIds.subtract(deletedIds)
                quickSwipe.history.removeAll { deletedIds.contains($0.photoId) }

                cleanupSummary = CleanupSummary(trashedCount: deletedIds.count, freedBytes: freedBytes)
            case .cancelled:
                showToast("Limpieza cancelada. No se modificó ninguna foto.")
            case .failed(let message):
                showToast(message)
            }
        }
    }

    // MARK: - Settings

    func updateSettings(_ updated: ScanSettings) {
        settings = updated
        repository.saveSettings(updated)
        if scanResult.hasBeenScanned && !isScanning {
            reclassifyTask?.cancel()
            let current = scanResult
            reclassifyTask = Task {
                let refreshed = await repository.reclassify(current: current, settings: updated)
                guard !Task.isCancelled else { return }
                let validIds = Set(refreshed.analyzedPhotos.map(\.id))
                let preselected = defaultPreselectedIds(refreshed)
                self.scanResult = refreshed
                self.selectedPhotoIds = self.selectedPhotoIds.intersection(validIds).union(preselected)
            }
        }
    }

    func resetSettings() {
        let defaults = repository.resetSettings()
        updateSettings(defaults)
    }

    func showToast(_ message: String) {
        toastMessage = message
        Task {
            try? await Task.sleep(nanoseconds: 2_800_000_000)
            if toastMessage == message {
                toastMessage = nil
            }
        }
    }

    private func defaultPreselectedIds(_ result: ScanResult) -> Set<String> {
        Set(result.duplicateGroups.flatMap(\.redundantPhotos).map(\.id))
    }
}
