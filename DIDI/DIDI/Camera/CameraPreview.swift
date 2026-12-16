import AVFoundation
import SwiftUI

struct CameraPreview: UIViewRepresentable {
    let layer: AVCaptureVideoPreviewLayer
    let orientationChanged: (UIInterfaceOrientation) -> Void

    func makeUIView(context: Context) -> PreviewHost {
        PreviewHost(preview: layer, orientationChanged: orientationChanged)
    }

    func updateUIView(_ uiView: PreviewHost, context: Context) { uiView.setNeedsLayout() }

    final class PreviewHost: UIView {
        let preview: AVCaptureVideoPreviewLayer
        let orientationChanged: (UIInterfaceOrientation) -> Void
        private var lastOrientation: UIInterfaceOrientation?

        init(preview: AVCaptureVideoPreviewLayer,
             orientationChanged: @escaping (UIInterfaceOrientation) -> Void) {
            self.preview = preview
            self.orientationChanged = orientationChanged
            super.init(frame: .zero)
            backgroundColor = .black
            layer.addSublayer(preview)
        }

        required init?(coder: NSCoder) { fatalError("Use init(preview:orientationChanged:)") }

        override func layoutSubviews() {
            super.layoutSubviews()
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            preview.frame = bounds
            CATransaction.commit()
            if let value = window?.windowScene?.interfaceOrientation, value != lastOrientation {
                lastOrientation = value
                orientationChanged(value)
            }
        }
    }
}
