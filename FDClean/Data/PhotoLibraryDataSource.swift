import Foundation
import Photos

enum LibraryPermissionState: Equatable {
    case notDetermined
    case authorizedFull
    case authorizedLimited
    case denied
    case restricted

    var statusLabel: String {
        switch self {
        case .notDetermined: return "Sin configurar"
        case .authorizedFull: return "Acceso completo"
        case .authorizedLimited: return "Acceso limitado"
        case .denied: return "Denegado"
        case .restricted: return "Restringido por el dispositivo"
        }
    }
}

enum SafeTrashResult {
    case movedToRecentlyDeleted(deletedIds: Set<String>, freedBytes: Int64)
    case cancelled
    case failed(String)
}

/// PhotoKit data source for reading local iPhone photos and moving confirmed photos
/// into iOS's 30-day "Eliminado recientemente" (Recently Deleted) bin.
final class PhotoLibraryDataSource {

    func currentPermissionState() -> LibraryPermissionState {
        mapStatus(PHPhotoLibrary.authorizationStatus(for: .readWrite))
    }

    /// Requests read/write photo library access using the callback API invoked from Main Thread
    /// so iOS reliably presents the system permission sheet across iOS 16–26.
    func requestPermission(completion: @escaping (LibraryPermissionState) -> Void) {
        DispatchQueue.main.async {
            let current = PHPhotoLibrary.authorizationStatus(for: .readWrite)
            if current != .notDetermined {
                completion(self.mapStatus(current))
                return
            }
            PHPhotoLibrary.requestAuthorization(for: .readWrite) { newStatus in
                DispatchQueue.main.async {
                    completion(self.mapStatus(newStatus))
                }
            }
        }
    }

    private func mapStatus(_ status: PHAuthorizationStatus) -> LibraryPermissionState {
        switch status {
        case .authorized:
            return .authorizedFull
        case .limited:
            return .authorizedLimited
        case .notDetermined:
            return .notDetermined
        case .restricted:
            return .restricted
        case .denied:
            return .denied
        @unknown default:
            return .denied
        }
    }

    /// Queries all local image assets from the iPhone Photos library off the main thread.
    /// Avoids per-asset PHAssetResource XPC round-trips so libraries with 10,000+ photos
    /// index in milliseconds without freezing the UI.
    func fetchAllImages() async -> [(asset: PHAsset, item: PhotoItem)] {
        await Task.detached(priority: .userInitiated) {
            let whatsAppIds = self.fetchWhatsAppAssetIdentifiers()

            let fetchOptions = PHFetchOptions()
            fetchOptions.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
            fetchOptions.predicate = NSPredicate(format: "mediaType == %d", PHAssetMediaType.image.rawValue)

            let assetsResult = PHAsset.fetchAssets(with: fetchOptions)
            var output: [(PHAsset, PhotoItem)] = []
            output.reserveCapacity(assetsResult.count)

            assetsResult.enumerateObjects { asset, idx, _ in
                let isScreenshot = asset.mediaSubtypes.contains(.photoScreenshot)
                let isWhatsApp = whatsAppIds.contains(asset.localIdentifier)
                let estimatedBytes = self.estimateFileSize(asset: asset, isScreenshot: isScreenshot)
                let displayName = isScreenshot ? "Captura_\(idx + 1).PNG" : "IMG_\(idx + 1).HEIC"

                let item = PhotoItem(
                    id: asset.localIdentifier,
                    displayName: displayName,
                    sizeBytes: estimatedBytes,
                    creationDate: asset.creationDate ?? asset.modificationDate,
                    width: asset.pixelWidth,
                    height: asset.pixelHeight,
                    isScreenshot: isScreenshot,
                    isWhatsApp: isWhatsApp
                )
                output.append((asset, item))
            }
            return output
        }.value
    }

    /// Moves selected photos to iOS's built-in "Eliminado recientemente" (30-day recovery)
    /// after displaying Apple's native confirmation sheet.
    func moveToRecentlyDeleted(photos: [PhotoItem]) async -> SafeTrashResult {
        guard !photos.isEmpty else {
            return .failed("No hay fotos seleccionadas.")
        }

        let ids = photos.map(\.id)
        let fetchResult = PHAsset.fetchAssets(withLocalIdentifiers: ids, options: nil)
        var assets: [PHAsset] = []
        fetchResult.enumerateObjects { asset, _, _ in
            assets.append(asset)
        }

        guard !assets.isEmpty else {
            return .failed("No se encontraron las fotos seleccionadas en la fototeca.")
        }

        do {
            try await PHPhotoLibrary.shared().performChanges {
                PHAssetChangeRequest.deleteAssets(assets as NSArray)
            }
            let deletedIds = Set(assets.map(\.localIdentifier))
            let freedBytes = photos
                .filter { deletedIds.contains($0.id) }
                .reduce(Int64(0)) { $0 + $1.sizeBytes }
            return .movedToRecentlyDeleted(deletedIds: deletedIds, freedBytes: freedBytes)
        } catch {
            if let photosError = error as? PHPhotosError, photosError.code == .userCancelled {
                return .cancelled
            }
            return .failed("No se pudo mover a Eliminado recientemente: \(error.localizedDescription)")
        }
    }

    private func fetchWhatsAppAssetIdentifiers() -> Set<String> {
        var ids = Set<String>()
        let albums = PHAssetCollection.fetchAssetCollections(
            with: .album,
            subtype: .any,
            options: nil
        )
        albums.enumerateObjects { collection, _, _ in
            let title = (collection.localizedTitle ?? "").lowercased()
            guard title.contains("whatsapp") else { return }
            let assets = PHAsset.fetchAssets(in: collection, options: nil)
            assets.enumerateObjects { asset, _, _ in
                if asset.mediaType == .image {
                    ids.insert(asset.localIdentifier)
                }
            }
        }
        return ids
    }

    private func estimateFileSize(asset: PHAsset, isScreenshot: Bool) -> Int64 {
        let pixels = Int64(max(1, asset.pixelWidth)) * Int64(max(1, asset.pixelHeight))
        // Typical iPhone 11 compression: PNG screenshots ~0.45 B/px, HEIC camera photos ~0.22 B/px
        let bytesPerPixel = isScreenshot ? 0.45 : 0.22
        return max(65_536, Int64(Double(pixels) * bytesPerPixel))
    }
}
