import Foundation
import Photos
import UIKit

/// Thread-safe guard ensuring a CheckedContinuation is resumed at most once even if
/// PHImageManager invokes its callback multiple times.
private final class OnceContinuation<T>: @unchecked Sendable {
    private let lock = NSLock()
    private var continuation: CheckedContinuation<T, Never>?

    init(_ continuation: CheckedContinuation<T, Never>) {
        self.continuation = continuation
    }

    func resume(returning value: T) {
        lock.lock()
        let cont = continuation
        continuation = nil
        lock.unlock()
        cont?.resume(returning: value)
    }
}

/// Fast, non-blocking thumbnail analyzer tuned for iPhone 11 (A13 Bionic, 4 GB RAM).
/// Uses true asynchronous PHImageManager calls (`isSynchronous = false`) so Swift's
/// cooperative thread pool and the UI thread are never starved or frozen.
final class LocalPhotoAnalyzer {

    private let thumbTargetSize = CGSize(width: 220, height: 220)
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
                    return await self.analyzeSingleAsync(
                        asset: entry.asset,
                        item: entry.item,
                        settings: settings,
                        now: now
                    )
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
                        return await self.analyzeSingleAsync(
                            asset: entry.asset,
                            item: entry.item,
                            settings: settings,
                            now: now
                        )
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

    private func analyzeSingleAsync(
        asset: PHAsset,
        item: PhotoItem,
        settings: ScanSettings,
        now: Date
    ) async -> AnalyzedPhoto? {
        guard let image = await loadLocalThumbnail(for: asset) else {
            return nil
        }
        return autoreleasepool {
            guard let metrics = ImageMetrics.analyze(uiImage: image, maxDim: 160) else {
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

    private func loadLocalThumbnail(for asset: PHAsset) async -> UIImage? {
        await withCheckedContinuation { rawContinuation in
            let once = OnceContinuation(rawContinuation)
            let options = PHImageRequestOptions()
            options.isSynchronous = false
            options.deliveryMode = .fastFormat
            options.resizeMode = .fast
            // 100% local & offline: reads cached device thumbnail without iCloud network traffic
            options.isNetworkAccessAllowed = false

            // Use PHImageManager.default() lazily only after Photos permission is granted
            PHImageManager.default().requestImage(
                for: asset,
                targetSize: thumbTargetSize,
                contentMode: .aspectFit,
                options: options
            ) { image, _ in
                once.resume(returning: image)
            }
        }
    }
}
