import AVFoundation
import UIKit

/// All capture graph mutations and start/stop operations use one serial queue.
/// Preview layer geometry is owned by CameraPreview on the main thread.
final class CameraEngine {
    let rearLayer = AVCaptureVideoPreviewLayer()
    let frontLayer = AVCaptureVideoPreviewLayer()

    private let queue = DispatchQueue(label: "didi.capture.session", qos: .userInitiated)
    private var session: AVCaptureSession?
    private var observers: [NSObjectProtocol] = []
    private var meters: [FrameMeter] = []
    private var orientation: AVCaptureVideoOrientation = .landscapeRight
    private var generation = 0
    private var targetWord = "book"
    var onEvent: ((CameraEvent) -> Void)?

    init() {
        rearLayer.videoGravity = .resizeAspectFill
        frontLayer.videoGravity = .resizeAspectFill
    }

    static var supportsDual: Bool {
        guard AVCaptureMultiCamSession.isMultiCamSupported else { return false }
        let discovery = devices()
        guard let rear = discovery.devices.first(where: { $0.position == .back }),
              let front = discovery.devices.first(where: { $0.position == .front }) else { return false }
        return discovery.supportedMultiCamDeviceSets.contains {
            $0.contains(rear) && $0.contains(front)
        }
    }

    private static func devices() -> AVCaptureDevice.DiscoverySession {
        AVCaptureDevice.DiscoverySession(deviceTypes: [.builtInWideAngleCamera],
                                        mediaType: .video, position: .unspecified)
    }

    func start(mode: CameraMode) {
        queue.async { [weak self] in
            guard let self else { return }
            self.tearDown()
            guard AVCaptureDevice.authorizationStatus(for: .video) == .authorized else {
                self.emit(.failed("카메라 권한이 필요합니다. 보호자와 함께 설정을 확인해 주세요."))
                return
            }
            do {
                if mode == .dual && !Self.supportsDual {
                    throw CameraFailure.message("이 iPad에서는 전·후면 동시 실행을 지원하지 않습니다. 후면 단독 모드를 선택해 주세요.")
                }
                let capture: AVCaptureSession = mode == .dual ? AVCaptureMultiCamSession() : AVCaptureSession()
                self.session = capture
                try self.configure(capture, mode: mode)
                if let multi = capture as? AVCaptureMultiCamSession,
                   multi.hardwareCost > 1 || multi.systemPressureCost > 1 {
                    throw CameraFailure.message("현재 듀얼 카메라 설정의 기기 부하가 높습니다. 후면 단독 모드로 이용해 주세요.")
                }
                self.observe(capture)
                capture.startRunning()
                guard capture.isRunning else {
                    throw CameraFailure.message("카메라를 시작하지 못했습니다. 다른 카메라 앱을 닫고 다시 시도해 주세요.")
                }
                let details: String
                if let multi = capture as? AVCaptureMultiCamSession {
                    details = String(format: "설정 24 fps · 하드웨어 비용 %.2f · 압력 비용 %.2f",
                                     multi.hardwareCost, multi.systemPressureCost)
                } else {
                    details = "단독 카메라 · 설정 24 fps"
                }
                self.emit(.ready(mode, details))
            } catch {
                self.tearDown()
                self.emit(.failed(error.localizedDescription))
            }
        }
    }

    func stop() {
        // Keep the engine alive until shutdown finishes, even if its view is dismissed.
        queue.async { [self] in
            tearDown()
            emit(.stopped)
        }
    }

    func setTarget(_ word: String) {
        queue.async { [weak self] in
            self?.targetWord = word
            self?.meters.forEach { $0.detector?.setPreferred(word) }
        }
    }

    func setOrientation(_ value: UIInterfaceOrientation) {
        let video: AVCaptureVideoOrientation
        switch value {
        case .landscapeLeft: video = .landscapeLeft
        case .landscapeRight: video = .landscapeRight
        default: return
        }
        queue.async { [weak self] in
            guard let self else { return }
            self.orientation = video
            for connection in self.session?.connections ?? [] {
                if connection.isVideoOrientationSupported { connection.videoOrientation = video }
            }
        }
    }

    private func configure(_ capture: AVCaptureSession, mode: CameraMode) throws {
        capture.beginConfiguration()
        defer { capture.commitConfiguration() }
        capture.sessionPreset = .inputPriority
        capture.automaticallyConfiguresApplicationAudioSession = false
        let positions: [AVCaptureDevice.Position] = mode == .dual ? [.back, .front] : [mode == .rear ? .back : .front]
        for position in positions {
            try attach(position, to: capture, multi: mode == .dual)
        }
    }

    private func attach(_ position: AVCaptureDevice.Position, to capture: AVCaptureSession,
                        multi: Bool) throws {
        guard let device = Self.devices().devices.first(where: { $0.position == position }) else {
            throw CameraFailure.message("사용 가능한 카메라가 없습니다. 실제 iPad에서 실행해 주세요.")
        }
        // Conservative validation baseline: the smallest suitable 16:9 format at 24 fps.
        // Do not assume every format of a MultiCam-capable device supports MultiCam.
        let formats = device.formats.filter { format in
            let d = CMVideoFormatDescriptionGetDimensions(format.formatDescription)
            return (!multi || format.isMultiCamSupported) && d.width >= 640 && d.width <= 1280
                && abs(Double(d.width) / Double(d.height) - 16.0 / 9.0) < 0.05
                && format.videoSupportedFrameRateRanges.contains { $0.minFrameRate <= 24 && $0.maxFrameRate >= 24 }
        }.sorted {
            CMVideoFormatDescriptionGetDimensions($0.formatDescription).width <
            CMVideoFormatDescriptionGetDimensions($1.formatDescription).width
        }
        guard let format = formats.first else {
            throw CameraFailure.message("검증용 16:9 / 24 fps 포맷을 사용할 수 없습니다. 이 기기의 포맷 조정이 필요합니다.")
        }
        let input = try AVCaptureDeviceInput(device: device)
        guard capture.canAddInput(input) else { throw CameraFailure.message("카메라 입력을 연결할 수 없습니다.") }
        capture.addInputWithNoConnections(input)
        try device.lockForConfiguration()
        device.activeFormat = format
        device.activeVideoMinFrameDuration = CMTime(value: 1, timescale: 24)
        device.activeVideoMaxFrameDuration = CMTime(value: 1, timescale: 24)
        device.unlockForConfiguration()

        guard let port = input.ports.first(where: { $0.mediaType == .video }) else {
            throw CameraFailure.message("카메라 영상 포트를 찾을 수 없습니다.")
        }
        let layer = position == .back ? rearLayer : frontLayer
        layer.setSessionWithNoConnection(capture)
        let preview = AVCaptureConnection(inputPort: port, videoPreviewLayer: layer)
        try connect(preview, to: capture, mirror: position == .front)

        let output = AVCaptureVideoDataOutput()
        output.alwaysDiscardsLateVideoFrames = true
        output.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarFullRange]
        guard capture.canAddOutput(output) else { throw CameraFailure.message("프레임 확인 출력을 연결할 수 없습니다.") }
        capture.addOutputWithNoConnections(output)
        let samples = AVCaptureConnection(inputPorts: [port], output: output)
        try connect(samples, to: capture, mirror: false)
        let token = generation
        let meter = FrameMeter(position: position) { [weak self] event in
            self?.queue.async { [weak self] in
                guard let self, self.generation == token else { return }
                self.emit(event)
            }
        }
        if position == .back { meter.detector = ObjectDetector(preferred: targetWord) }
        meters.append(meter)
        output.setSampleBufferDelegate(meter, queue: DispatchQueue(label: "didi.frames.\(position.rawValue)"))
    }

    private func connect(_ connection: AVCaptureConnection, to capture: AVCaptureSession,
                         mirror: Bool) throws {
        guard capture.canAddConnection(connection) else { throw CameraFailure.message("카메라 영상 연결에 실패했습니다.") }
        capture.addConnection(connection)
        if connection.isVideoOrientationSupported { connection.videoOrientation = orientation }
        if connection.isVideoMirroringSupported {
            connection.automaticallyAdjustsVideoMirroring = false
            connection.isVideoMirrored = mirror
        }
    }

    private func observe(_ capture: AVCaptureSession) {
        let center = NotificationCenter.default
        let token = generation
        for name in [AVCaptureSession.wasInterruptedNotification, AVCaptureSession.runtimeErrorNotification,
                     ProcessInfo.thermalStateDidChangeNotification] {
            let object: AnyObject? = name == ProcessInfo.thermalStateDidChangeNotification ? nil : capture
            observers.append(center.addObserver(forName: name, object: object, queue: nil) { [weak self] note in
                let reason = (note.userInfo?[AVCaptureSessionInterruptionReasonKey] as? NSNumber)?.intValue
                self?.queue.async { [weak self] in
                    guard let self, self.generation == token else { return }
                    if name == ProcessInfo.thermalStateDidChangeNotification {
                        guard ProcessInfo.processInfo.thermalState == .serious || ProcessInfo.processInfo.thermalState == .critical else { return }
                    }
                    self.tearDown()
                    if name == AVCaptureSession.runtimeErrorNotification {
                        self.emit(.failed("카메라 실행 오류가 발생했습니다. 다시 시작하거나 단독 모드를 선택해 주세요."))
                    } else if name == ProcessInfo.thermalStateDidChangeNotification {
                        self.emit(.interrupted("iPad 온도가 높아 카메라를 멈췄습니다. 기기를 식힌 뒤 다시 시작해 주세요."))
                    } else {
                        self.emit(.interrupted("카메라가 중단되었습니다 (코드 \(reason ?? -1)). 사용 가능한 상태에서 다시 시작해 주세요."))
                    }
                }
            })
        }
    }

    private func tearDown() {
        generation += 1
        observers.forEach { NotificationCenter.default.removeObserver($0) }
        observers.removeAll()
        if let session {
            if session.isRunning { session.stopRunning() }
            for output in session.outputs {
                (output as? AVCaptureVideoDataOutput)?.setSampleBufferDelegate(nil, queue: nil)
            }
            rearLayer.session = nil
            frontLayer.session = nil
        }
        session = nil
        meters.removeAll()
    }

    private func emit(_ event: CameraEvent) {
        DispatchQueue.main.async { [weak self] in self?.onEvent?(event) }
    }

    deinit { observers.forEach { NotificationCenter.default.removeObserver($0) } }
}
