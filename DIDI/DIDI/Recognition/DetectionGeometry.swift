import Foundation
import CoreGraphics

struct DetectedObject: Identifiable, Equatable {
    var id: UUID
    var word: String
    var confidence: Float
    var box: CGRect // Vision coordinates: normalized, bottom-left origin.
    var imageSize: CGSize
    var stable: Bool
    var tracking: Bool
}

enum DetectionGeometry {
    static func overlap(_ a: CGRect, _ b: CGRect) -> CGFloat {
        let intersect = a.intersection(b)
        guard !intersect.isNull else { return 0 }
        let area = intersect.width * intersect.height
        let union = a.width * a.height + b.width * b.height - area
        return union > 0 ? area / union : 0
    }
    /// Same oriented image and resizeAspectFill geometry as the rear preview.
    static func screenRect(_ box: CGRect, image: CGSize, view: CGSize) -> CGRect {
        guard image.width > 0, image.height > 0 else { return .zero }
        let scale = max(view.width / image.width, view.height / image.height)
        let width = image.width * scale, height = image.height * scale
        return CGRect(x: (view.width - width) / 2 + box.minX * width,
                      y: (view.height - height) / 2 + (1 - box.maxY) * height,
                      width: box.width * width, height: box.height * height)
    }
}

struct StabilityGate {
    private(set) var id = UUID()
    private(set) var word: String?
    private(set) var box = CGRect.zero
    private var since = 0.0
    private var lastSeen = 0.0
    private var hits = 0
    mutating func detect(word: String, box: CGRect, time: Double) -> Bool {
        if self.word != word || time - lastSeen > 0.8 || DetectionGeometry.overlap(self.box, box) < 0.15 {
            self.word = word; since = time; hits = 0; id = UUID()
        }
        self.box = box; lastSeen = time; hits += 1
        return hits >= 3 && time - since >= 0.6
    }
    mutating func follow(_ box: CGRect) { self.box = box }
    mutating func reset() { self = StabilityGate() }
}
