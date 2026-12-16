import AVFoundation

enum CameraMode: String, CaseIterable, Identifiable {
    case dual, rear, front
    var id: String { rawValue }
    var title: String {
        switch self {
        case .dual: return "듀얼 카메라"
        case .rear: return "후면 단독"
        case .front: return "전면 단독"
        }
    }
}

enum CameraEvent {
    case ready(CameraMode, String)
    case stopped
    case interrupted(String)
    case failed(String)
    case frames(AVCaptureDevice.Position, Int, Double)
    case recognition(DetectedObject?)
    case detectorStatus(String)
}

enum CameraFailure: LocalizedError {
    case message(String)
    var errorDescription: String? {
        switch self { case .message(let text): return text }
    }
}
