import Foundation

enum CleanCategory: String, CaseIterable, Identifiable, Hashable {
    case blurry
    case duplicates
    case oldScreenshots
    case exposure

    var id: String { rawValue }
}

enum ExposureIssue: Equatable {
    case none
    case tooDark
    case overexposed
}

enum ScanPhase: Equatable {
    case idle
    case readingGallery
    case analyzingImages
    case groupingDuplicates
    case completed
    case error
}

struct PhotoItem: Identifiable, Hashable {
    let id: String // PHAsset.localIdentifier
    let displayName: String
    let sizeBytes: Int64
    let creationDate: Date?
    let width: Int
    let height: Int
    let isScreenshot: Bool
    let isWhatsApp: Bool

    var pixelCount: Int64 {
        Int64(width) * Int64(height)
    }
}

struct AnalyzedPhoto: Identifiable, Hashable {
    let photo: PhotoItem
    let sharpnessScore: Float
    let averageBrightness: Float
    let darkPixelRatio: Float
    let brightPixelRatio: Float
    let brightnessStdDev: Float
    let dHash: UInt64
    let isBlurry: Bool
    let exposureIssue: ExposureIssue
    let isOldScreenshotOrMeme: Bool
    let ageDays: Int

    var id: String { photo.id }

    var isLowInformation: Bool {
        sharpnessScore < 4.0 && brightnessStdDev < 6.0
    }
}

struct DuplicateGroup: Identifiable, Hashable {
    let groupId: Int
    let photos: [AnalyzedPhoto]
    let bestShotId: String

    var id: Int { groupId }

    var redundantPhotos: [AnalyzedPhoto] {
        photos.filter { $0.id != bestShotId }
    }

    var recoverableBytes: Int64 {
        redundantPhotos.reduce(0) { $0 + $1.photo.sizeBytes }
    }
}

struct ScanSettings: Equatable {
    var blurThreshold: Float = ScanSettings.defaultBlurThreshold
    var oldScreenshotDays: Int = ScanSettings.defaultOldScreenshotDays
    var duplicateMaxDistance: Int = ScanSettings.defaultDuplicateMaxDistance
    var darkBrightnessThreshold: Float = ScanSettings.defaultDarkThreshold
    var brightBrightnessThreshold: Float = ScanSettings.defaultBrightThreshold

    static let defaultBlurThreshold: Float = 110
    static let minBlurThreshold: Float = 30
    static let maxBlurThreshold: Float = 300

    static let defaultOldScreenshotDays: Int = 30
    static let minOldScreenshotDays: Int = 7
    static let maxOldScreenshotDays: Int = 180

    static let defaultDuplicateMaxDistance: Int = 6
    static let minDuplicateMaxDistance: Int = 2
    static let maxDuplicateMaxDistance: Int = 10

    static let defaultDarkThreshold: Float = 28
    static let defaultBrightThreshold: Float = 232
}

struct ScanProgress: Equatable {
    var phase: ScanPhase = .idle
    var processedCount: Int = 0
    var totalCount: Int = 0
    var failedThumbnails: Int = 0

    var fraction: Double {
        switch phase {
        case .completed:
            return 1.0
        case .groupingDuplicates:
            return 0.96
        default:
            guard totalCount > 0 else { return 0.0 }
            return min(0.95, max(0.0, Double(processedCount) / Double(totalCount)))
        }
    }
}

struct CategorySummary: Equatable {
    let category: CleanCategory
    let itemCount: Int
    let recoverableBytes: Int64
    let groupCount: Int
}

struct ScanResult: Equatable {
    var totalGalleryPhotos: Int = 0
    var analyzedPhotos: [AnalyzedPhoto] = []
    var blurryPhotos: [AnalyzedPhoto] = []
    var duplicateGroups: [DuplicateGroup] = []
    var oldScreenshotPhotos: [AnalyzedPhoto] = []
    var exposurePhotos: [AnalyzedPhoto] = []
    var unreadableCount: Int = 0
    var scannedAt: Date? = nil

    var hasBeenScanned: Bool { scannedAt != nil }

    var uniqueCandidatePhotos: [AnalyzedPhoto] {
        var seen = Set<String>()
        var result: [AnalyzedPhoto] = []

        func appendUnique(_ item: AnalyzedPhoto) {
            if seen.insert(item.id).inserted {
                result.append(item)
            }
        }

        blurryPhotos.forEach(appendUnique)
        for group in duplicateGroups {
            group.redundantPhotos.forEach(appendUnique)
        }
        oldScreenshotPhotos.forEach(appendUnique)
        exposurePhotos.forEach(appendUnique)
        return result
    }

    var totalRecoverableBytes: Int64 {
        uniqueCandidatePhotos.reduce(0) { $0 + $1.photo.sizeBytes }
    }

    var totalCandidateCount: Int {
        uniqueCandidatePhotos.count
    }

    func summary(for category: CleanCategory) -> CategorySummary {
        switch category {
        case .blurry:
            return CategorySummary(
                category: category,
                itemCount: blurryPhotos.count,
                recoverableBytes: blurryPhotos.reduce(0) { $0 + $1.photo.sizeBytes },
                groupCount: 0
            )
        case .duplicates:
            return CategorySummary(
                category: category,
                itemCount: duplicateGroups.reduce(0) { $0 + $1.redundantPhotos.count },
                recoverableBytes: duplicateGroups.reduce(0) { $0 + $1.recoverableBytes },
                groupCount: duplicateGroups.count
            )
        case .oldScreenshots:
            return CategorySummary(
                category: category,
                itemCount: oldScreenshotPhotos.count,
                recoverableBytes: oldScreenshotPhotos.reduce(0) { $0 + $1.photo.sizeBytes },
                groupCount: 0
            )
        case .exposure:
            return CategorySummary(
                category: category,
                itemCount: exposurePhotos.count,
                recoverableBytes: exposurePhotos.reduce(0) { $0 + $1.photo.sizeBytes },
                groupCount: 0
            )
        }
    }

    func photos(for category: CleanCategory) -> [AnalyzedPhoto] {
        switch category {
        case .blurry: return blurryPhotos
        case .duplicates: return duplicateGroups.flatMap(\.photos)
        case .oldScreenshots: return oldScreenshotPhotos
        case .exposure: return exposurePhotos
        }
    }
}

struct CleanupSummary: Identifiable, Equatable {
    let id = UUID()
    let trashedCount: Int
    let freedBytes: Int64
}
