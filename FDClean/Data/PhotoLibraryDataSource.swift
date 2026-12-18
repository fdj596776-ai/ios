import Foundation
import Photos

enum LibraryPermissionState: Equatable {
    case notDetermined
    case authorizedFull
    case authorizedLimited
    case denied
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

    func requestPermission() async -> LibraryPermissionState {
        let status = await PHPhotoLibrary.requestAuthorization(for: .readWrite)
        return mapStatus(status)
    }

    private func mapStatus(_ status: PHAuthorizationStatus) -> LibraryPermissionState {
        switch status {
        case .authorized:
            return .authorizedFull
        case .limited:
            return .authorizedLimited
        case .notDetermined:
            return .notDetermined
        case .denied, .restricted:
            return .denied
        @unknown default:
            return .denied
        }
    }

    /// Queries all local image assets from the iPhone Photos library off the main thread.
    func fetchAllImages() async -> [(asset: PHAsset, item: PhotoItem)] {
        await Task.detached(priority: .userInitiated) {
            let whatsAppIds = self.fetchWhatsAppAssetIdentifiers()

            let fetchOptions = PHFetchOptions()
            fetchOptions.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
            fetchOptions.predicate = NSPredicate(format: "mediaType == %d", PHAssetMediaType.image.rawValue)

            let assetsResult = PHAsset.fetchAssets(with: fetchOptions)
            var output: [(PHAsset, PhotoItem)] = []
            output.reserveCapacity(assetsResult.count)

            assetsResult.enumerateObjects { asset, _, _ in
                let resources = PHAssetResource.assetResources(for: asset)
                let primaryResource = resources.first(where: { $0.type == .photo }) ?? resources.first
                let displayName = primaryResource?.originalFilename ?? "Foto"
                let fileSize = self.resolveFileSize(resource: primaryResource, asset: asset)
                let isScreenshot = asset.mediaSubtypes.contains(.photoScreenshot)
                let isWhatsApp = whatsAppIds.contains(asset.localIdentifier)

                let item = PhotoItem(
                    id: asset.localIdentifier,
                    displayName: displayName,
                    sizeBytes: fileSize,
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
                PHAssetChangeRequest.deleteAssets(assets as NSFastEnumeration)
            }
            let deletedIds = Set(assets.map(\.localIdentifier))
            let freedBytes = photos
                .filter { deletedIds.contains($0.id) }
                .reduce(Int64(0)) { $0 + $1.sizeBytes }
            return .movedToRecentlyDeleted(deletedIds: deletedIds, freedBytes: freedBytes)
        } catch let error as NSError {
            if error.domain == PHPhotosErrorDomain && error.code == PHPhotosError.userCancelled.rawValue {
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

    private func resolveFileSize(resource: PHAssetResource?, asset: PHAsset) -> Int64 {
        if let resource, let unsignedSize = resource.value(forKey: "fileSize") as? Int64, unsignedSize > 0 {
            return unsignedSize
        }
        // Fallback byte estimate (~0.24 bytes per pixel for HEIC/JPEG on iPhone 11 12MP camera)
        let pixels = Int64(max(1, asset.pixelWidth)) * Int64(max(1, asset.pixelHeight))
        return max(65_536, Int64(Double(pixels) * 0.24))
    }
}
