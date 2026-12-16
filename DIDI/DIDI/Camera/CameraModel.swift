import AVFoundation
import SwiftUI

@MainActor
final class CameraModel: ObservableObject {
    let engine = CameraEngine()
    let supportsDual = CameraEngine.supportsDual
    @Published var mode: CameraMode
    @Published private(set) var message = "카메라가 꺼져 있습니다."
    @Published private(set) var running = false
    @Published private(set) var busy = false
    @Published private(set) var denied = false
    @Published private(set) var diagnostics = ""
    @Published private(set) var rearFrames = 0
    @Published private(set) var frontFrames = 0
    @Published private(set) var rearFPS = 0.0
    @Published private(set) var frontFPS = 0.0
    @Published private(set) var detected: DetectedObject?
    @Published private(set) var recognitionStatus = "사물을 찾을 준비를 하고 있어요."
    private var detectionExpiry: Task<Void, Never>?
    private var wantsCamera = false
    private var requestID = 0

    init() {
        mode = CameraEngine.supportsDual ? .dual : .rear
        engine.onEvent = { [weak self] event in self?.receive(event) }
    }

    func start() {
        guard !busy else { return }
        wantsCamera = true
        requestID += 1
        let token = requestID
        busy = true
        denied = false
        message = "카메라를 준비하고 있어요…"
        rearFrames = 0
        frontFrames = 0
        rearFPS = 0
        frontFPS = 0
        diagnostics = ""
        Task {
            let allowed: Bool
            switch AVCaptureDevice.authorizationStatus(for: .video) {
            case .authorized: allowed = true
            case .notDetermined: allowed = await AVCaptureDevice.requestAccess(for: .video)
            default: allowed = false
            }
            guard token == requestID, wantsCamera else { return }
            guard allowed else {
                denied = true
                busy = false
                message = "카메라 권한이 꺼져 있습니다. 보호자와 함께 iPad 설정에서 허용해 주세요."
                return
            }
            engine.start(mode: mode)
        }
    }

    func stop() {
        detectionExpiry?.cancel()
        detected = nil
        requestID += 1 // A delayed permission response must never reopen the camera.
        wantsCamera = false
        busy = false
        running = false
        message = "카메라가 꺼져 있습니다. 다시 시작하려면 시작 버튼을 눌러 주세요."
        engine.stop()
    }

    func changeMode(_ newMode: CameraMode) {
        guard !busy else { return }
        stop()
        mode = newMode
        start()
    }

    private func receive(_ event: CameraEvent) {
        // Old shutdown messages must not override a newly requested startup.
        if case .stopped = event {
            if !wantsCamera { running = false; busy = false }
            return
        }
        guard wantsCamera else { return }
        switch event {
        case .recognition(let value):
            detected = value
            detectionExpiry?.cancel()
            detectionExpiry = Task { [weak self] in
                do { try await Task.sleep(for: .seconds(0.8)) } catch { return }
                self?.detected = nil
            }
        case .detectorStatus(let status): recognitionStatus = status
        case .ready(_, let details):
            busy = false
            running = true
            diagnostics = details
            message = "카메라 연결됨 · 수신 프레임을 확인해 주세요."
        case .failed(let text), .interrupted(let text):
            detected = nil
            detectionExpiry?.cancel()
            busy = false
            running = false
            wantsCamera = false
            message = text
        case .frames(let position, let count, let fps):
            if position == .back { rearFrames = count; rearFPS = fps }
            else { frontFrames = count; frontFPS = fps }
        case .stopped: break
        }
    }
}
