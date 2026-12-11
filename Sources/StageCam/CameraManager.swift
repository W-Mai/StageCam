import AVFoundation
import AppKit
import Combine
import CoreMedia
import Foundation

struct CameraFormatOption: Identifiable, Hashable {
    let id: String
    let width: Int32
    let height: Int32
    let maxFps: Double
    let formatIndex: Int

    var label: String {
        let fpsStr = maxFps >= 59.5 ? "60fps" : String(format: "%.0ffps", maxFps)
        let tag: String
        if width >= 3840 {
            tag = "4K"
        } else if width >= 1920 {
            tag = "1080p"
        } else if width >= 1280 {
            tag = "720p"
        } else {
            tag = "\(width)×\(height)"
        }
        return "\(tag) (\(width)×\(height)) · \(fpsStr)"
    }

    var shortBadge: String {
        let fpsStr = maxFps >= 59.5 ? "60" : String(format: "%.0f", maxFps)
        if width >= 3840 { return "4K·\(fpsStr)" }
        if width >= 1920 { return "1080p·\(fpsStr)" }
        return "\(width)×\(height)"
    }
}

struct CameraItem: Identifiable, Hashable {
    let id: String
    let name: String
    let deviceType: AVCaptureDevice.DeviceType
    let isContinuity: Bool
    let isDeskView: Bool

    var sfSymbol: String {
        if isDeskView { return "camera.viewfinder" }
        if isContinuity { return "iphone.rear.camera" }
        if deviceType == .external { return "web.camera" }
        return "laptopcomputer"
    }

    var shortTag: String {
        if isDeskView { return "超广角桌面" }
        if isContinuity { return "iPhone 主摄" }
        if deviceType == .external { return "外接镜头" }
        return "内置镜头"
    }
}

final class CameraManager: NSObject, ObservableObject {
    let session = AVCaptureSession()
    private let sessionQueue = DispatchQueue(label: "stagecam.session.queue")
    private let photoOutput = AVCapturePhotoOutput()

    @Published var devices: [CameraItem] = []
    @Published var selectedDeviceID: String?
    @Published var formatOptions: [CameraFormatOption] = []
    @Published var selectedFormatID: String?

    @Published var authStatus: AVAuthorizationStatus = AVCaptureDevice.authorizationStatus(for: .video)
    @Published var statusMessage: String = "正在搜索相机…"
    @Published var isRunning: Bool = false

    // View & optics controls
    @Published var zoom: CGFloat = 1.0
    @Published var panOffset: CGSize = .zero
    @Published var rotationDegrees: Int = 0
    @Published var isMirrored: Bool = false
    @Published var fillMode: Bool = true
    @Published var isFrozen: Bool = false

    // Hardware camera controls
    @Published var isLockedAEAF: Bool = false
    @Published var supportsCenterStage: Bool = false
    @Published var centerStageEnabled: Bool = false
    @Published var toastMessage: String?

    private var currentDevice: AVCaptureDevice?
    private var currentInput: AVCaptureDeviceInput?
    private var discoverySession: AVCaptureDevice.DiscoverySession?
    private var observers: [NSObjectProtocol] = []
    private var toastTask: DispatchWorkItem?
    private var photoCaptureDelegate: PhotoCaptureHelper?

    override init() {
        super.init()
        AVCaptureDevice.centerStageControlMode = .cooperative
        setupDiscovery()
        requestAccessAndStart()
    }

    deinit {
        for token in observers {
            NotificationCenter.default.removeObserver(token)
        }
        sessionQueue.async { [session] in
            if session.isRunning { session.stopRunning() }
        }
    }

    private func setupDiscovery() {
        let types: [AVCaptureDevice.DeviceType] = [
            .continuityCamera,
            .deskViewCamera,
            .external,
            .builtInWideAngleCamera,
        ]
        discoverySession = AVCaptureDevice.DiscoverySession(
            deviceTypes: types,
            mediaType: .video,
            position: .unspecified
        )

        let nc = NotificationCenter.default
        observers.append(
            nc.addObserver(forName: AVCaptureDevice.wasConnectedNotification, object: nil, queue: .main) { [weak self] _ in
                self?.refreshDevices(autoPreferContinuity: true)
            }
        )
        observers.append(
            nc.addObserver(forName: AVCaptureDevice.wasDisconnectedNotification, object: nil, queue: .main) { [weak self] _ in
                self?.refreshDevices(autoPreferContinuity: false)
            }
        )
    }

    func requestAccessAndStart() {
        let status = AVCaptureDevice.authorizationStatus(for: .video)
        DispatchQueue.main.async { self.authStatus = status }
        switch status {
        case .authorized:
            refreshDevices(autoPreferContinuity: true)
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                DispatchQueue.main.async {
                    self?.authStatus = granted ? .authorized : .denied
                    if granted {
                        self?.refreshDevices(autoPreferContinuity: true)
                    } else {
                        self?.statusMessage = "未获得相机权限，请在 系统设置 → 隐私与安全性 → 相机 中允许 StageCam"
                    }
                }
            }
        default:
            DispatchQueue.main.async {
                self.statusMessage = "请在 系统设置 → 隐私与安全性 → 相机 中启用 StageCam 权限"
            }
        }
    }

    func refreshDevices(autoPreferContinuity: Bool) {
        let rawDevices = discoverySession?.devices ?? []
        let items: [CameraItem] = rawDevices
            .map { dev in
                let isDesk = dev.deviceType == .deskViewCamera
                let isCont = dev.deviceType == .continuityCamera
                    || dev.localizedName.localizedCaseInsensitiveContains("iPhone")
                return CameraItem(
                    id: dev.uniqueID,
                    name: dev.localizedName,
                    deviceType: dev.deviceType,
                    isContinuity: isCont && !isDesk,
                    isDeskView: isDesk
                )
            }
            .sorted { lhs, rhs in
                func rank(_ c: CameraItem) -> Int {
                    if c.isContinuity { return 0 }
                    if c.isDeskView { return 1 }
                    if c.deviceType == .external { return 2 }
                    return 3
                }
                let r1 = rank(lhs), r2 = rank(rhs)
                return r1 != r2 ? r1 < r2 : lhs.name < rhs.name
            }

        DispatchQueue.main.async {
            self.devices = items
            if items.isEmpty {
                self.statusMessage = "未检测到相机（将 iPhone 靠近 Mac 并开启“连续互通相机”）"
                self.selectedDeviceID = nil
                return
            }
            // Prefer newly plugged Continuity Camera if nothing selected or autoPreferContinuity
            if let current = self.selectedDeviceID, items.contains(where: { $0.id == current }) {
                if autoPreferContinuity,
                   let cont = items.first(where: { $0.isContinuity }),
                   let curItem = items.first(where: { $0.id == current }),
                   !curItem.isContinuity && !curItem.isDeskView {
                    self.selectDevice(id: cont.id)
                }
            } else if let first = items.first {
                self.selectDevice(id: first.id)
            }
        }
    }

    func selectDevice(id: String) {
        guard let dev = discoverySession?.devices.first(where: { $0.uniqueID == id }) else { return }
        DispatchQueue.main.async {
            self.selectedDeviceID = id
            self.isFrozen = false
            self.isLockedAEAF = false
            self.statusMessage = "正在连接 \(dev.localizedName)…"
        }

        sessionQueue.async { [weak self] in
            guard let self else { return }
            self.session.beginConfiguration()
            if let old = self.currentInput {
                self.session.removeInput(old)
                self.currentInput = nil
            }

            do {
                let input = try AVCaptureDeviceInput(device: dev)
                if self.session.canAddInput(input) {
                    self.session.addInput(input)
                    self.currentInput = input
                    self.currentDevice = dev
                }
                if !self.session.outputs.contains(self.photoOutput),
                   self.session.canAddOutput(self.photoOutput) {
                    self.session.addOutput(self.photoOutput)
                }
            } catch {
                self.session.commitConfiguration()
                DispatchQueue.main.async {
                    self.statusMessage = "连接失败：\(error.localizedDescription)"
                }
                return
            }

            // Collect deduplicated formats sorted by resolution desc, then fps desc
            var bestByKey: [String: CameraFormatOption] = [:]
            for (idx, fmt) in dev.formats.enumerated() {
                let dims = CMVideoFormatDescriptionGetDimensions(fmt.formatDescription)
                let maxFps = fmt.videoSupportedFrameRateRanges.map(\.maxFrameRate).max() ?? 30
                let key = "\(dims.width)x\(dims.height)@\(Int(round(maxFps)))"
                let opt = CameraFormatOption(
                    id: key,
                    width: dims.width,
                    height: dims.height,
                    maxFps: maxFps,
                    formatIndex: idx
                )
                if bestByKey[key] == nil {
                    bestByKey[key] = opt
                }
            }
            let sortedFormats = bestByKey.values.sorted { a, b in
                let areaA = Int64(a.width) * Int64(a.height)
                let areaB = Int64(b.width) * Int64(b.height)
                if areaA != areaB { return areaA > areaB }
                return a.maxFps > b.maxFps
            }

            // Pick highest resolution format (up to 4K, >= 30fps) so zooming stays razor-sharp
            let preferred = sortedFormats.first(where: { $0.width <= 4096 && $0.maxFps >= 29.0 })
                ?? sortedFormats.first

            if let pick = preferred, pick.formatIndex < dev.formats.count {
                let targetFmt = dev.formats[pick.formatIndex]
                do {
                    try dev.lockForConfiguration()
                    dev.activeFormat = targetFmt
                    if dev.isFocusModeSupported(.continuousAutoFocus) {
                        dev.focusMode = .continuousAutoFocus
                    }
                    if dev.isExposureModeSupported(.continuousAutoExposure) {
                        dev.exposureMode = .continuousAutoExposure
                    }
                    if dev.isWhiteBalanceModeSupported(.continuousAutoWhiteBalance) {
                        dev.whiteBalanceMode = .continuousAutoWhiteBalance
                    }
                    dev.unlockForConfiguration()
                } catch {}
            }

            let csSupported = dev.activeFormat.isCenterStageSupported
            let csEnabled = AVCaptureDevice.isCenterStageEnabled

            self.session.commitConfiguration()
            if !self.session.isRunning {
                self.session.startRunning()
            }

            DispatchQueue.main.async {
                self.formatOptions = Array(sortedFormats.prefix(12))
                self.selectedFormatID = preferred?.id
                self.supportsCenterStage = csSupported
                self.centerStageEnabled = csEnabled
                self.isRunning = self.session.isRunning
                self.statusMessage = dev.localizedName
                self.showToast("已切换：\(dev.localizedName)")
            }
        }
    }

    func selectFormat(id: String) {
        guard let opt = formatOptions.first(where: { $0.id == id }) else { return }
        DispatchQueue.main.async { self.selectedFormatID = id }
        sessionQueue.async { [weak self] in
            guard let self, let dev = self.currentDevice, opt.formatIndex < dev.formats.count else { return }
            let target = dev.formats[opt.formatIndex]
            do {
                try dev.lockForConfiguration()
                dev.activeFormat = target
                dev.unlockForConfiguration()
                let csSup = dev.activeFormat.isCenterStageSupported
                DispatchQueue.main.async {
                    self.supportsCenterStage = csSup
                    self.showToast("分辨率：\(opt.shortBadge)")
                }
            } catch {
                DispatchQueue.main.async {
                    self.showToast("格式切换失败")
                }
            }
        }
    }

    func cycleLens() {
        guard devices.count > 1 else {
            showToast("当前仅检测到 1 个可用镜头")
            return
        }
        let idx = devices.firstIndex(where: { $0.id == selectedDeviceID }) ?? -1
        let next = devices[(idx + 1) % devices.count]
        selectDevice(id: next.id)
    }

    func setZoom(_ value: CGFloat) {
        let clamped = min(max(value, 1.0), 8.0)
        zoom = clamped
        if clamped <= 1.001 {
            panOffset = .zero
        }
    }

    func adjustZoom(factor: CGFloat) {
        setZoom(zoom * factor)
    }

    func resetView() {
        zoom = 1.0
        panOffset = .zero
        rotationDegrees = 0
        isMirrored = false
        showToast("已复位画面")
    }

    func rotateClockwise() {
        rotationDegrees = (rotationDegrees + 90) % 360
        showToast("旋转 \(rotationDegrees)°")
    }

    func toggleMirror() {
        isMirrored.toggle()
        showToast(isMirrored ? "镜像已开启" : "镜像已关闭")
    }

    func toggleFreeze() {
        isFrozen.toggle()
        showToast(isFrozen ? "画面已定格" : "已恢复实时预览")
    }

    func toggleAEAFLock() {
        let wantLock = !isLockedAEAF
        sessionQueue.async { [weak self] in
            guard let self, let dev = self.currentDevice else { return }
            do {
                try dev.lockForConfiguration()
                if wantLock {
                    if dev.isFocusModeSupported(.locked) { dev.focusMode = .locked }
                    if dev.isExposureModeSupported(.locked) { dev.exposureMode = .locked }
                    if dev.isWhiteBalanceModeSupported(.locked) { dev.whiteBalanceMode = .locked }
                } else {
                    if dev.isFocusModeSupported(.continuousAutoFocus) { dev.focusMode = .continuousAutoFocus }
                    if dev.isExposureModeSupported(.continuousAutoExposure) { dev.exposureMode = .continuousAutoExposure }
                    if dev.isWhiteBalanceModeSupported(.continuousAutoWhiteBalance) { dev.whiteBalanceMode = .continuousAutoWhiteBalance }
                }
                dev.unlockForConfiguration()
                DispatchQueue.main.async {
                    self.isLockedAEAF = wantLock
                    self.showToast(wantLock ? "AE/AF 已锁定" : "自动对焦/曝光已恢复")
                }
            } catch {
                DispatchQueue.main.async {
                    self.showToast("该镜头不支持 AE/AF 锁定")
                }
            }
        }
    }

    func toggleCenterStage() {
        guard supportsCenterStage else {
            showToast("当前镜头/分辨率不支持人物居中")
            return
        }
        let next = !centerStageEnabled
        AVCaptureDevice.centerStageControlMode = .cooperative
        AVCaptureDevice.isCenterStageEnabled = next
        centerStageEnabled = AVCaptureDevice.isCenterStageEnabled
        showToast(centerStageEnabled ? "人物居中已开启" : "人物居中已关闭（固定构图）")
    }

    func focusAtNormalizedPoint(_ point: CGPoint) {
        sessionQueue.async { [weak self] in
            guard let self, let dev = self.currentDevice else { return }
            do {
                try dev.lockForConfiguration()
                var changed = false
                if dev.isFocusPointOfInterestSupported {
                    dev.focusPointOfInterest = point
                    if dev.isFocusModeSupported(.autoFocus) {
                        dev.focusMode = .autoFocus
                    }
                    changed = true
                }
                if dev.isExposurePointOfInterestSupported {
                    dev.exposurePointOfInterest = point
                    if dev.isExposureModeSupported(.autoExpose) {
                        dev.exposureMode = .autoExpose
                    }
                    changed = true
                }
                dev.unlockForConfiguration()
                if changed {
                    DispatchQueue.main.async {
                        self.showToast("已重新对焦与测光")
                    }
                }
            } catch {}
        }
    }

    func captureSnapshot() {
        let settings = AVCapturePhotoSettings()
        let helper = PhotoCaptureHelper { [weak self] data in
            guard let self else { return }
            if let data, let desktop = FileManager.default.urls(for: .desktopDirectory, in: .userDomainMask).first {
                let fmt = DateFormatter()
                fmt.dateFormat = "yyyyMMdd-HHmmss"
                let url = desktop.appendingPathComponent("StageCam-\(fmt.string(from: Date())).jpg")
                do {
                    try data.write(to: url)
                    DispatchQueue.main.async {
                        self.showToast("已保存截图到桌面：\(url.lastPathComponent)")
                    }
                    return
                } catch {}
            }
            DispatchQueue.main.async {
                self.showToast("截图失败")
            }
        }
        photoCaptureDelegate = helper
        photoOutput.capturePhoto(with: settings, delegate: helper)
    }

    func showToast(_ text: String) {
        toastTask?.cancel()
        toastMessage = text
        let work = DispatchWorkItem { [weak self] in
            self?.toastMessage = nil
        }
        toastTask = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.8, execute: work)
    }
}

private final class PhotoCaptureHelper: NSObject, AVCapturePhotoCaptureDelegate {
    private let completion: (Data?) -> Void
    init(completion: @escaping (Data?) -> Void) {
        self.completion = completion
    }

    func photoOutput(
        _ output: AVCapturePhotoOutput,
        didFinishProcessingPhoto photo: AVCapturePhoto,
        error: Error?
    ) {
        if error != nil {
            completion(nil)
            return
        }
        completion(photo.fileDataRepresentation())
    }
}
