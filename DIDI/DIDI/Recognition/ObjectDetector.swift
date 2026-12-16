import AVFoundation
import Vision
import CoreML

/// Owned by one rear FrameMeter. Vision work runs serially on that sample queue;
/// late frames are dropped by AVFoundation rather than accumulated in memory.
final class ObjectDetector {
    static let labels = ["book": "book", "cup": "cup", "chair": "chair", "diningtable": "table",
                         "dining table": "table", "teddy bear": "teddy bear", "bottle": "bottle",
                         "pottedplant": "plant", "potted plant": "plant"]
    private var request: VNCoreMLRequest?
    private var loadAttempted = false
    private var tracker: VNTrackObjectRequest?
    private var sequence = VNSequenceRequestHandler()
    private var gate = StabilityGate()
    private var last: DetectedObject?
    private var lastFrame = -Double.infinity
    private var lastDetection = -Double.infinity
    private var lastOrientation: AVCaptureVideoOrientation?
    private let lock = NSLock()
    private var preferred: String
    private var appliedPreferred = ""

    init(preferred: String) { self.preferred = preferred }
    func setPreferred(_ word: String) { lock.lock(); preferred = word; lock.unlock() }

    func process(_ sample: CMSampleBuffer, orientation: AVCaptureVideoOrientation,
                 report: (CameraEvent) -> Void) {
        let now = CMTimeGetSeconds(CMSampleBufferGetPresentationTimeStamp(sample))
        guard now.isFinite, now - lastFrame >= 1.0 / 12,
              let pixel = CMSampleBufferGetImageBuffer(sample) else { return }
        lastFrame = now
        lock.lock(); let target = preferred; lock.unlock()
        if target != appliedPreferred || orientation != lastOrientation {
            clear(); lastDetection = -.infinity; appliedPreferred = target; lastOrientation = orientation
            report(.recognition(nil))
        }
        do {
            if !loadAttempted {
                loadAttempted = true
                guard let url = Bundle.main.url(forResource: "YOLOv3TinyFP16", withExtension: "mlmodelc") else {
                    throw CameraFailure.message("사물 인식 모델이 앱에 포함되지 않았습니다.")
                }
                let config = MLModelConfiguration()
                config.computeUnits = .all
                let model = try VNCoreMLModel(for: MLModel(contentsOf: url, configuration: config))
                request = VNCoreMLRequest(model: model)
                request?.imageCropAndScaleOption = .scaleFill
                report(.detectorStatus("사물 찾기 준비 완료"))
            }
            guard let request else { return }
            let imageSize = CGSize(width: CGFloat(CVPixelBufferGetWidth(pixel)), height: CGFloat(CVPixelBufferGetHeight(pixel)))
            let interval = ProcessInfo.processInfo.thermalState == .fair ? 0.6 : 0.25
            if now - lastDetection >= interval {
                lastDetection = now
                // AVCaptureVideoDataOutput already rotates pixels with videoOrientation.
                try VNImageRequestHandler(cvPixelBuffer: pixel, orientation: .up).perform([request])
                guard let observations = request.results as? [VNRecognizedObjectObservation] else {
                    throw CameraFailure.message("사물 인식 모델의 출력 형식이 맞지 않습니다.")
                }
                let candidates = observations.filter {
                    guard let label = $0.labels.first else { return false }
                    return label.confidence >= 0.45 && Self.labels[label.identifier] == target
                }
                // Prefer continuity over a new, larger instance of the same class.
                let best = candidates.max { a, b in
                    let aScore = CGFloat(a.labels.first?.confidence ?? 0) + DetectionGeometry.overlap(gate.box, a.boundingBox)
                    let bScore = CGFloat(b.labels.first?.confidence ?? 0) + DetectionGeometry.overlap(gate.box, b.boundingBox)
                    return aScore < bScore
                }
                guard let best, let label = best.labels.first, let word = Self.labels[label.identifier] else {
                    clear(); report(.recognition(nil)); return
                }
                let stable = gate.detect(word: word, box: best.boundingBox, time: now)
                tracker = VNTrackObjectRequest(detectedObjectObservation: best)
                tracker?.trackingLevel = .fast
                sequence = VNSequenceRequestHandler()
                let result = DetectedObject(id: gate.id, word: word, confidence: label.confidence,
                                            box: best.boundingBox, imageSize: imageSize, stable: stable, tracking: false)
                last = result
                report(.recognition(result))
            } else if let tracker, var result = last {
                try sequence.perform([tracker], on: pixel, orientation: .up)
                guard let observation = tracker.results?.first as? VNDetectedObjectObservation,
                      observation.confidence >= 0.4 else {
                    clear(); report(.recognition(nil)); return
                }
                tracker.inputObservation = observation
                gate.follow(observation.boundingBox)
                result.box = observation.boundingBox
                result.imageSize = imageSize
                result.tracking = true
                last = result
                report(.recognition(result))
            }
        } catch {
            clear()
            report(.recognition(nil))
            report(.detectorStatus("사물 인식을 사용할 수 없습니다: \(error.localizedDescription)"))
        }
    }
    private func clear() {
        tracker = nil; last = nil; gate.reset(); sequence = VNSequenceRequestHandler()
    }
}
