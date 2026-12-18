import XCTest
@testable import FDClean

final class LocalEngineTests: XCTestCase {

    private func makePhoto(
        id: String,
        sizeBytes: Int64 = 2_000_000,
        creationDate: Date = Date(),
        isScreenshot: Bool = false,
        isWhatsApp: Bool = false,
        width: Int = 4032,
        height: Int = 3024
    ) -> PhotoItem {
        PhotoItem(
            id: id,
            displayName: "IMG_\(id).HEIC",
            sizeBytes: sizeBytes,
            creationDate: creationDate,
            width: width,
            height: height,
            isScreenshot: isScreenshot,
            isWhatsApp: isWhatsApp
        )
    }

    func testLaplacianVarianceSeparatesSharpFromBlurryAndFlat() {
        let w = 64
        let h = 64

        var sharp = [Float](repeating: 0, count: w * h)
        var blurry = [Float](repeating: 0, count: w * h)
        let flat = [Float](repeating: 120, count: w * h)

        for y in 0..<h {
            for x in 0..<w {
                sharp[y * w + x] = (((x / 4) + (y / 4)) % 2 == 0) ? 230 : 25
                blurry[y * w + x] = 128 + 40 * sin(Float(x) * 0.1)
            }
        }

        let sharpVar = ImageMetrics.computeLaplacianVariance(sharp, width: w, height: h)
        let blurVar = ImageMetrics.computeLaplacianVariance(blurry, width: w, height: h)
        let flatVar = ImageMetrics.computeLaplacianVariance(flat, width: w, height: h)

        XCTAssertGreaterThan(sharpVar, 500)
        XCTAssertLessThan(blurVar, 10)
        XCTAssertEqual(flatVar, 0, accuracy: 0.001)
    }

    func testDHashGroupsBurstShotsAndSeparatesDistinctScenes() {
        let w = 72
        let h = 64
        var sceneA = [Float](repeating: 0, count: w * h)
        var sceneABurst = [Float](repeating: 0, count: w * h)
        var sceneB = [Float](repeating: 0, count: w * h)

        for y in 0..<h {
            for x in 0..<w {
                let base = min(220, Float(x) * 2.5 + Float(y) * 1.2)
                let valA = (x > 36 && y < 32) ? min(255, base + 30) : base
                sceneA[y * w + x] = valA
                sceneABurst[y * w + x] = min(255, valA * 0.92 + 5)
                sceneB[y * w + x] = min(255, Float(w - x) * 2.5 + Float(h - y) * 1.2)
            }
        }

        let hashA = ImageMetrics.computeDHash64(sceneA, width: w, height: h)
        let hashBurst = ImageMetrics.computeDHash64(sceneABurst, width: w, height: h)
        let hashB = ImageMetrics.computeDHash64(sceneB, width: w, height: h)

        XCTAssertLessThanOrEqual(ImageMetrics.hammingDistance(hashA, hashBurst), 4)
        XCTAssertGreaterThan(ImageMetrics.hammingDistance(hashA, hashB), 20)
    }

    func testDuplicateClustererSelectsSharpestAsBestShot() {
        let baseHash: UInt64 = 0x5A3C9F127B4E8D01
        let p1 = analyzed(id: "1", hash: baseHash, sharpness: 180)
        let p2Sharpest = analyzed(id: "2", hash: baseHash ^ 0b101, sharpness: 440)
        let p3 = analyzed(id: "3", hash: baseHash ^ 0b11, sharpness: 210)
        let unrelated = analyzed(id: "4", hash: ~baseHash, sharpness: 300)
        let black1 = analyzed(id: "5", hash: 0, sharpness: 0.5, stdDev: 1)
        let black2 = analyzed(id: "6", hash: 0, sharpness: 0.5, stdDev: 1)

        let groups = DuplicateClusterer.findDuplicateGroups(
            photos: [p1, p2Sharpest, p3, unrelated, black1, black2],
            maxHammingDistance: 6
        )

        XCTAssertEqual(groups.count, 1)
        XCTAssertEqual(groups[0].bestShotId, "2")
        XCTAssertEqual(Set(groups[0].redundantPhotos.map(\.id)), Set(["1", "3"]))
    }

    func testOldScreenshotsAndWhatsAppRespectDaysThreshold() {
        let now = Date()
        let day: TimeInterval = 86_400
        let settings = ScanSettings(oldScreenshotDays: 30)
        let normalMetrics = ImageMetrics.RawImageMetrics(
            sharpnessScore: 300,
            brightness: ImageMetrics.BrightnessStats(averageBrightness: 120, darkPixelRatio: 0.05, brightPixelRatio: 0.05, stdDev: 45),
            dHash: 0x123456789ABCDEF0
        )

        let oldShot = makePhoto(id: "s1", creationDate: now.addingTimeInterval(-45 * day), isScreenshot: true)
        let newShot = makePhoto(id: "s2", creationDate: now.addingTimeInterval(-5 * day), isScreenshot: true)
        let oldWhatsApp = makePhoto(id: "w1", creationDate: now.addingTimeInterval(-60 * day), isWhatsApp: true)
        let oldCamera = makePhoto(id: "c1", creationDate: now.addingTimeInterval(-90 * day))

        XCTAssertTrue(PhotoClassifier.classify(photo: oldShot, metrics: normalMetrics, settings: settings, now: now).isOldScreenshotOrMeme)
        XCTAssertFalse(PhotoClassifier.classify(photo: newShot, metrics: normalMetrics, settings: settings, now: now).isOldScreenshotOrMeme)
        XCTAssertTrue(PhotoClassifier.classify(photo: oldWhatsApp, metrics: normalMetrics, settings: settings, now: now).isOldScreenshotOrMeme)
        XCTAssertFalse(PhotoClassifier.classify(photo: oldCamera, metrics: normalMetrics, settings: settings, now: now).isOldScreenshotOrMeme)
    }

    func testExposureClassification() {
        let settings = ScanSettings()
        let dark = ImageMetrics.BrightnessStats(averageBrightness: 14, darkPixelRatio: 0.96, brightPixelRatio: 0, stdDev: 5)
        let bright = ImageMetrics.BrightnessStats(averageBrightness: 244, darkPixelRatio: 0, brightPixelRatio: 0.93, stdDev: 8)
        let ok = ImageMetrics.BrightnessStats(averageBrightness: 128, darkPixelRatio: 0.08, brightPixelRatio: 0.06, stdDev: 52)

        XCTAssertEqual(PhotoClassifier.classifyExposure(dark, settings: settings), .tooDark)
        XCTAssertEqual(PhotoClassifier.classifyExposure(bright, settings: settings), .overexposed)
        XCTAssertEqual(PhotoClassifier.classifyExposure(ok, settings: settings), .none)
    }

    private func analyzed(id: String, hash: UInt64, sharpness: Float, stdDev: Float = 45) -> AnalyzedPhoto {
        AnalyzedPhoto(
            photo: makePhoto(id: id),
            sharpnessScore: sharpness,
            averageBrightness: 120,
            darkPixelRatio: 0.05,
            brightPixelRatio: 0.05,
            brightnessStdDev: stdDev,
            dHash: hash,
            isBlurry: false,
            exposureIssue: .none,
            isOldScreenshotOrMeme: false,
            ageDays: 2
        )
    }
}
