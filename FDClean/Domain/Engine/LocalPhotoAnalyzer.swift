import Foundation
import Photos
import UIKit

/// Fast, memory-safe thumbnail analyzer tuned for iPhone 11 (A13 Bionic, 4 GB RAM).
/// Uses PHImageManager with `isNetworkAccessAllowed = false` (100% local, zero iCloud traffic)
/// and `autoreleasepool` per thumbnail to keep memory usage flat.
final class LocalPhotoAnalyzer {

    private let imageManager = PHCachingImageManager()
    private let thumbTargetSize = CGSize(width: 240, height: 240)
    private let concurrencyLimit = 4

    func analyze(
        entries: [(asset: PHAsset, item: PhotoItem)],
        settings: ScanSettings,
        onProgress: @escaping @Sendable (ScanProgress) -> Void
    ) async throws -> ScanResult {
        let total = entries.count
        let now = Date()

        if total == 0 {
            onProgress(ScanProgress(phase: .completed, processedCount: 0, totalCount: 0))
            return ScanResult(totalGalleryPhotos: 0, scannedAt: now)
        }

        onProgress(ScanProgress(phase: .analyzingImages, processedCount: 0, totalCount: total))

        let progressStep = max(1, total / 120)
        var analyzed: [AnalyzedPhoto] = []
        analyzed.reserveCapacity(total)
        var processed = 0
        var failed = 0

        try await withThrowingTaskGroup(of: AnalyzedPhoto?.self) { group in
            var nextIndex = 0
            let initialBatch = min(concurrencyLimit, total)

            for _ in 0..<initialBatch {
                let entry = entries[nextIndex]
                nextIndex += 1
                group.addTask { [self] in
                    try Task.checkCancellation()
                    return self.analyzeSingle(asset: entry.asset, item: entry.item, settings: settings, now: now)
                }
            }

            while let result = try await group.next() {
                try Task.checkCancellation()
                processed += 1
                if let item = result {
                    analyzed.append(item)
                } else {
                    failed += 1
                }

                if processed == total || processed % progressStep == 0 {
                    onProgress(
                        ScanProgress(
                            phase: .analyzingImages,
                            processedCount: processed,
                            totalCount: total,
                            failedThumbnails: failed
                        )
                    )
                }

                if nextIndex < total {
                    let entry = entries[nextIndex]
                    nextIndex += 1
                    group.addTask { [self] in
                        try Task.checkCancellation()
                        return self.analyzeSingle(asset: entry.asset, item: entry.item, settings: settings, now: now)
                    }
                }
            }
        }

        try Task.checkCancellation()
        onProgress(
            ScanProgress(
                phase: .groupingDuplicates,
                processedCount: total,
                totalCount: total,
                failedThumbnails: failed
            )
        )

        let finalResult = PhotoClassifier.buildScanResult(
            analyzedPhotos: analyzed,
            totalGalleryPhotos: total,
            unreadableCount: failed,
            settings: settings,
            scannedAt: Date()
        )

        onProgress(
            ScanProgress(
                phase: .completed,
                processedCount: total,
                totalCount: total,
                failedThumbnails: failed
            )
        )
        return finalResult
    }

    private func analyzeSingle(
        asset: PHAsset,
        item: PhotoItem,
        settings: ScanSettings,
        now: Date
    ) -> AnalyzedPhoto? {
        autoreleasepool {
            let options = PHImageRequestOptions()
            options.isSynchronous = true
            options.deliveryMode = .fastFormat
            options.resizeMode = .fast
            // 100% local & offline: never fetch from iCloud network
            options.isNetworkAccessAllowed = false

            var decodedCGImage: CGImage?
            imageManager.requestImage(
                for: asset,
                targetSize: thumbTargetSize,
                contentMode: .aspectFit,
                options: options
            ) { image, _ in
                decodedCGImage = image?.cgImage
            }

            guard let cgImage = decodedCGImage,
                  let metrics = ImageMetrics.analyze(cgImage: cgImage, maxDim: 160) else {
                return nil
            }

            return PhotoClassifier.classify(
                photo: item,
                metrics: metrics,
                settings: settings,
                now: now
            )
        }
    }
}
