import Foundation

/// Groups near-identical photos and burst shots via 64-bit dHash and exact
/// Pigeonhole Multi-Index Hashing, picking the sharpest shot as "Mejor toma".
enum DuplicateClusterer {

    static func findDuplicateGroups(
        photos: [AnalyzedPhoto],
        maxHammingDistance: Int
    ) -> [DuplicateGroup] {
        guard photos.count >= 2 else { return [] }
        let threshold = min(16, max(0, maxHammingDistance))

        // Exclude flat/solid blank images (e.g., pitch-black pocket shots)
        let eligible = photos.filter { !$0.isLowInformation }
        guard eligible.count >= 2 else { return [] }

        let ordered = eligible.sorted { a, b in
            if a.sharpnessScore != b.sharpnessScore { return a.sharpnessScore > b.sharpnessScore }
            if a.photo.pixelCount != b.photo.pixelCount { return a.photo.pixelCount > b.photo.pixelCount }
            if a.photo.sizeBytes != b.photo.sizeBytes { return a.photo.sizeBytes > b.photo.sizeBytes }
            return a.id < b.id
        }

        let n = ordered.count
        let numBands = min(16, max(1, threshold + 1))
        var bandShifts = [Int](repeating: 0, count: numBands)
        var bandMasks = [UInt64](repeating: 0, count: numBands)
        let baseBits = 64 / numBands
        let extraBits = 64 % numBands
        var cursor = 0
        for b in 0..<numBands {
            let width = baseBits + (b < extraBits ? 1 : 0)
            bandShifts[b] = cursor
            bandMasks[b] = width >= 64 ? UInt64.max : ((UInt64(1) << UInt64(width)) - 1)
            cursor += width
        }

        var buckets = Array(repeating: [Int: [Int]](), count: numBands)
        for i in 0..<n {
            let h = ordered[i].dHash
            for b in 0..<numBands {
                let key = Int((h >> UInt64(bandShifts[b])) & bandMasks[b])
                buckets[b][key, default: []].append(i)
            }
        }

        var assigned = [Bool](repeating: false, count: n)
        var seenStamp = [Int](repeating: 0, count: n)
        var currentStamp = 0
        var groups: [DuplicateGroup] = []
        var nextGroupId = 1

        for i in 0..<n {
            if assigned[i] { continue }
            let anchor = ordered[i]
            let anchorHash = anchor.dHash

            currentStamp += 1
            var members: [AnalyzedPhoto] = [anchor]

            for b in 0..<numBands {
                let key = Int((anchorHash >> UInt64(bandShifts[b])) & bandMasks[b])
                guard let candidates = buckets[b][key] else { continue }
                for cIdx in candidates {
                    if cIdx == i || assigned[cIdx] || seenStamp[cIdx] == currentStamp { continue }
                    seenStamp[cIdx] = currentStamp

                    let candidate = ordered[cIdx]
                    if ImageMetrics.hammingDistance(anchorHash, candidate.dHash) <= threshold &&
                        areAspectRatiosCompatible(anchor, candidate) {
                        members.append(candidate)
                        assigned[cIdx] = true
                    }
                }
            }

            if members.count >= 2 {
                assigned[i] = true
                let sortedMembers = members.sorted { a, b in
                    if a.sharpnessScore != b.sharpnessScore { return a.sharpnessScore > b.sharpnessScore }
                    if a.photo.pixelCount != b.photo.pixelCount { return a.photo.pixelCount > b.photo.pixelCount }
                    if a.photo.sizeBytes != b.photo.sizeBytes { return a.photo.sizeBytes > b.photo.sizeBytes }
                    return a.id < b.id
                }
                groups.append(
                    DuplicateGroup(
                        groupId: nextGroupId,
                        photos: sortedMembers,
                        bestShotId: sortedMembers[0].id
                    )
                )
                nextGroupId += 1
            }
        }

        return groups.sorted { $0.recoverableBytes > $1.recoverableBytes }
    }

    private static func areAspectRatiosCompatible(_ a: AnalyzedPhoto, _ b: AnalyzedPhoto) -> Bool {
        guard a.photo.width > 0, a.photo.height > 0, b.photo.width > 0, b.photo.height > 0 else {
            return true
        }
        let ratioA = Float(a.photo.width) / Float(a.photo.height)
        let ratioB = Float(b.photo.width) / Float(b.photo.height)
        let minR = min(ratioA, ratioB)
        let maxR = max(ratioA, ratioB)
        return (minR / maxR) >= 0.80
    }
}
