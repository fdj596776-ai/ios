import CoreGraphics
import Foundation
import UIKit

/// Pure on-device image analysis metrics (Laplacian variance, brightness stats, 64-bit dHash).
enum ImageMetrics {

    struct BrightnessStats: Equatable {
        let averageBrightness: Float
        let darkPixelRatio: Float
        let brightPixelRatio: Float
        let stdDev: Float
    }

    struct RawImageMetrics: Equatable {
        let sharpnessScore: Float
        let brightness: BrightnessStats
        let dHash: UInt64
    }

    /// Analyzes any UIImage (including CGImage-backed and CIImage/IOSurface-backed images on iOS).
    static func analyze(uiImage: UIImage, maxDim: Int = 160) -> RawImageMetrics? {
        if let cgImage = uiImage.cgImage {
            return analyze(cgImage: cgImage, maxDim: maxDim)
        }
        let size = uiImage.size
        guard size.width >= 3 && size.height >= 3 else { return nil }
        let maxSide = max(size.width, size.height)
        let scale = maxSide > CGFloat(maxDim) ? (CGFloat(maxDim) / maxSide) : 1.0
        let targetSize = CGSize(
            width: max(3, (size.width * scale).rounded()),
            height: max(3, (size.height * scale).rounded())
        )
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.0
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: targetSize, format: format)
        let rendered = renderer.image { _ in
            uiImage.draw(in: CGRect(origin: .zero, size: targetSize))
        }
        guard let cgImage = rendered.cgImage else { return nil }
        return analyze(cgImage: cgImage, maxDim: maxDim)
    }

    /// Downscales a CGImage into a lightweight grayscale buffer (max 160px on longest side)
    /// using CoreGraphics hardware acceleration for low RAM usage on iPhone 11.
    static func analyze(cgImage: CGImage, maxDim: Int = 160) -> RawImageMetrics? {
        let srcW = cgImage.width
        let srcH = cgImage.height
        guard srcW >= 3 && srcH >= 3 else { return nil }

        let maxSide = max(srcW, srcH)
        let scale = maxSide > maxDim ? (Float(maxDim) / Float(maxSide)) : 1.0
        let targetW = max(3, Int((Float(srcW) * scale).rounded()))
        let targetH = max(3, Int((Float(srcH) * scale).rounded()))

        var pixels = [UInt8](repeating: 0, count: targetW * targetH)
        let colorSpace = CGColorSpaceCreateDeviceGray()
        let ok: Bool = pixels.withUnsafeMutableBytes { rawBuffer in
            guard let baseAddress = rawBuffer.baseAddress,
                  let ctx = CGContext(
                    data: baseAddress,
                    width: targetW,
                    height: targetH,
                    bitsPerComponent: 8,
                    bytesPerRow: targetW,
                    space: colorSpace,
                    bitmapInfo: CGImageAlphaInfo.none.rawValue
                  ) else {
                return false
            }
            ctx.interpolationQuality = .medium
            ctx.draw(cgImage, in: CGRect(x: 0, y: 0, width: targetW, height: targetH))
            return true
        }

        guard ok else { return nil }
        let gray = pixels.map { Float($0) }
        return analyzeGrayscale(gray, width: targetW, height: targetH)
    }

    static func analyzeGrayscale(_ gray: [Float], width: Int, height: Int) -> RawImageMetrics {
        guard width >= 3 && height >= 3 && gray.count >= width * height else {
            return RawImageMetrics(
                sharpnessScore: 0,
                brightness: BrightnessStats(averageBrightness: 0, darkPixelRatio: 1, brightPixelRatio: 0, stdDev: 0),
                dHash: 0
            )
        }
        let sharpness = computeLaplacianVariance(gray, width: width, height: height)
        let brightness = computeBrightnessStats(gray)
        let hash = computeDHash64(gray, width: width, height: height)
        return RawImageMetrics(sharpnessScore: sharpness, brightness: brightness, dHash: hash)
    }

    /// Variance of the 3x3 discrete Laplacian kernel:
    ///  0  1  0
    ///  1 -4  1
    ///  0  1  0
    static func computeLaplacianVariance(_ gray: [Float], width: Int, height: Int) -> Float {
        guard width >= 3 && height >= 3 && gray.count >= width * height else { return 0 }
        let count = (width - 2) * (height - 2)
        guard count > 0 else { return 0 }

        var responses = [Float](repeating: 0, count: count)
        var sum = 0.0
        var idx = 0

        for y in 1..<(height - 1) {
            let row = y * width
            let top = row - width
            let bottom = row + width
            for x in 1..<(width - 1) {
                let lap = gray[top + x] +
                    gray[bottom + x] +
                    gray[row + x - 1] +
                    gray[row + x + 1] -
                    4.0 * gray[row + x]
                responses[idx] = lap
                idx += 1
                sum += Double(lap)
            }
        }

        let mean = sum / Double(count)
        var varSum = 0.0
        for r in responses {
            let diff = Double(r) - mean
            varSum += diff * diff
        }
        return Float(varSum / Double(count))
    }

    static func computeBrightnessStats(_ gray: [Float]) -> BrightnessStats {
        guard !gray.isEmpty else {
            return BrightnessStats(averageBrightness: 0, darkPixelRatio: 1, brightPixelRatio: 0, stdDev: 0)
        }

        var sum = 0.0
        var darkCount = 0
        var brightCount = 0
        for v in gray {
            sum += Double(v)
            if v < 24.0 { darkCount += 1 }
            if v > 238.0 { brightCount += 1 }
        }

        let n = Double(gray.count)
        let mean = sum / n
        var varSum = 0.0
        for v in gray {
            let diff = Double(v) - mean
            varSum += diff * diff
        }
        let stdDev = Float(sqrt(varSum / n))

        return BrightnessStats(
            averageBrightness: Float(mean),
            darkPixelRatio: Float(Double(darkCount) / n),
            brightPixelRatio: Float(Double(brightCount) / n),
            stdDev: stdDev
        )
    }

    /// 64-bit Difference Hash (dHash) computed over an area-averaged 9x8 grayscale grid.
    static func computeDHash64(_ gray: [Float], width: Int, height: Int) -> UInt64 {
        guard width > 0 && height > 0 && gray.count >= width * height else { return 0 }

        let gridW = 9
        let gridH = 8
        var small = [Float](repeating: 0, count: gridW * gridH)

        for gy in 0..<gridH {
            let yStart = min(height - 1, max(0, Int(floor(Double(gy) * Double(height) / Double(gridH)))))
            let yEnd = min(height, max(yStart + 1, Int(floor(Double(gy + 1) * Double(height) / Double(gridH)))))
            for gx in 0..<gridW {
                let xStart = min(width - 1, max(0, Int(floor(Double(gx) * Double(width) / Double(gridW)))))
                let xEnd = min(width, max(xStart + 1, Int(floor(Double(gx + 1) * Double(width) / Double(gridW)))))

                var blockSum = 0.0
                var blockCount = 0
                for y in yStart..<yEnd {
                    let row = y * width
                    for x in xStart..<xEnd {
                        blockSum += Double(gray[row + x])
                        blockCount += 1
                    }
                }
                small[gy * gridW + gx] = blockCount > 0 ? Float(blockSum / Double(blockCount)) : 0
            }
        }

        var hash: UInt64 = 0
        var bitIndex: UInt64 = 0
        for y in 0..<gridH {
            let row = y * gridW
            for x in 0..<8 {
                if small[row + x] > small[row + x + 1] {
                    hash |= (1 as UInt64) << bitIndex
                }
                bitIndex += 1
            }
        }
        return hash
    }

    static func hammingDistance(_ a: UInt64, _ b: UInt64) -> Int {
        (a ^ b).nonzeroBitCount
    }
}
