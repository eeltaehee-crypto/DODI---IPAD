import AVFoundation

/// Counts real samples only. No image/face/audio data is retained or written.
/// Each instance is called only on its dedicated sample queue.
final class FrameMeter: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate {
    private let position: AVCaptureDevice.Position
    private let report: (CameraEvent) -> Void
    private var total = 0
    private var intervalCount = 0
    private var intervalStart: Double?
    var detector: ObjectDetector?

    init(position: AVCaptureDevice.Position, report: @escaping (CameraEvent) -> Void) {
        self.position = position
        self.report = report
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer,
                       from connection: AVCaptureConnection) {
        let time = CMTimeGetSeconds(CMSampleBufferGetPresentationTimeStamp(sampleBuffer))
        guard time.isFinite else { return }
        detector?.process(sampleBuffer, orientation: connection.videoOrientation, report: report)
        total += 1
        intervalCount += 1
        guard let start = intervalStart else {
            intervalStart = time
            intervalCount = 0
            report(.frames(position, total, 0))
            return
        }
        let elapsed = time - start
        if elapsed >= 1 {
            report(.frames(position, total, Double(intervalCount) / elapsed))
            intervalStart = time
            intervalCount = 0
        }
    }
}
