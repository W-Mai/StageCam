import AVFoundation
import AppKit
import SwiftUI

struct CameraPreviewRepresentable: NSViewRepresentable {
    let session: AVCaptureSession
    @Binding var zoom: CGFloat
    @Binding var panOffset: CGSize
    let rotationDegrees: Int
    let isMirrored: Bool
    let fillMode: Bool
    let isFrozen: Bool
    let onFocusPoint: (CGPoint) -> Void
    let onResetView: () -> Void

    func makeNSView(context: Context) -> PreviewNSView {
        let view = PreviewNSView()
        view.previewLayer.session = session
        view.previewLayer.videoGravity = fillMode ? .resizeAspectFill : .resizeAspect
        view.onZoomDelta = { factor in
            let next = min(max(self.zoom * factor, 1.0), 8.0)
            self.zoom = next
            if next <= 1.001 {
                self.panOffset = .zero
            }
        }
        view.onPanDelta = { dx, dy, bounds in
            guard self.zoom > 1.001 else { return }
            let maxX = bounds.width * (self.zoom - 1.0) * 0.5
            let maxY = bounds.height * (self.zoom - 1.0) * 0.5
            let nx = min(max(self.panOffset.width + dx, -maxX), maxX)
            let ny = min(max(self.panOffset.height + dy, -maxY), maxY)
            self.panOffset = CGSize(width: nx, height: ny)
        }
        view.onFocusPoint = onFocusPoint
        view.onDoubleClick = onResetView
        return view
    }

    func updateNSView(_ nsView: PreviewNSView, context: Context) {
        nsView.previewLayer.videoGravity = fillMode ? .resizeAspectFill : .resizeAspect
        if let conn = nsView.previewLayer.connection {
            conn.isEnabled = !isFrozen
        }
        nsView.currentZoom = zoom
        nsView.applyTransform(
            zoom: zoom,
            pan: panOffset,
            rotationDegrees: rotationDegrees,
            mirrored: isMirrored
        )
    }
}

final class PreviewNSView: NSView {
    let previewLayer = AVCaptureVideoPreviewLayer()
    var currentZoom: CGFloat = 1.0
    var onZoomDelta: ((CGFloat) -> Void)?
    var onPanDelta: ((CGFloat, CGFloat, CGRect) -> Void)?
    var onFocusPoint: ((CGPoint) -> Void)?
    var onDoubleClick: (() -> Void)?

    private var lastDragPoint: CGPoint?
    private var lastZoom: CGFloat = 1.0
    private var lastPan: CGSize = .zero
    private var lastRot: Int = 0
    private var lastMirror: Bool = false

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.backgroundColor = NSColor.black.cgColor
        layer?.masksToBounds = true

        previewLayer.backgroundColor = NSColor.black.cgColor
        previewLayer.anchorPoint = CGPoint(x: 0.5, y: 0.5)
        layer?.addSublayer(previewLayer)

        let pinch = NSMagnificationGestureRecognizer(target: self, action: #selector(handlePinch(_:)))
        addGestureRecognizer(pinch)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layout() {
        super.layout()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        previewLayer.bounds = bounds
        previewLayer.position = CGPoint(x: bounds.midX, y: bounds.midY)
        applyTransform(zoom: lastZoom, pan: lastPan, rotationDegrees: lastRot, mirrored: lastMirror)
        CATransaction.commit()
    }

    func applyTransform(zoom: CGFloat, pan: CGSize, rotationDegrees: Int, mirrored: Bool) {
        lastZoom = zoom
        lastPan = pan
        lastRot = rotationDegrees
        lastMirror = mirrored

        let maxX = bounds.width * (zoom - 1.0) * 0.5
        let maxY = bounds.height * (zoom - 1.0) * 0.5
        let clampedX = zoom > 1.001 ? min(max(pan.width, -maxX), maxX) : 0
        let clampedY = zoom > 1.001 ? min(max(pan.height, -maxY), maxY) : 0

        var t = CATransform3DIdentity
        t = CATransform3DTranslate(t, clampedX, clampedY, 0)
        t = CATransform3DScale(t, mirrored ? -zoom : zoom, zoom, 1)
        if rotationDegrees != 0 {
            let rad = -CGFloat(rotationDegrees) * .pi / 180.0
            t = CATransform3DRotate(t, rad, 0, 0, 1)
        }

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        previewLayer.transform = t
        CATransaction.commit()
    }

    @objc private func handlePinch(_ recognizer: NSMagnificationGestureRecognizer) {
        let factor = 1.0 + recognizer.magnification
        recognizer.magnification = 0
        if factor > 0.1 {
            onZoomDelta?(factor)
        }
    }

    override func scrollWheel(with event: NSEvent) {
        let dy = event.scrollingDeltaY
        guard abs(dy) > 0.01 else { return }
        let sensitivity: CGFloat = event.hasPreciseScrollingDeltas ? 0.006 : 0.04
        let factor = exp(dy * sensitivity)
        onZoomDelta?(factor)
    }

    override func mouseDown(with event: NSEvent) {
        if event.clickCount == 2 {
            onDoubleClick?()
            return
        }
        let loc = convert(event.locationInWindow, from: nil)
        if event.modifierFlags.contains(.command) {
            let devPoint = previewLayer.captureDevicePointConverted(fromLayerPoint: loc)
            onFocusPoint?(devPoint)
            return
        }
        if currentZoom > 1.001 && !event.modifierFlags.contains(.option) {
            lastDragPoint = loc
        } else {
            window?.performDrag(with: event)
        }
    }

    override func mouseDragged(with event: NSEvent) {
        guard let prev = lastDragPoint, currentZoom > 1.001 else { return }
        let cur = convert(event.locationInWindow, from: nil)
        let dx = cur.x - prev.x
        let dy = cur.y - prev.y
        lastDragPoint = cur
        onPanDelta?(dx, dy, bounds)
    }

    override func mouseUp(with event: NSEvent) {
        lastDragPoint = nil
    }
}
