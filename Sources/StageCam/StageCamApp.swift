import AppKit
import SwiftUI

@main
struct StageCamApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @StateObject private var camera = CameraManager()
    @State private var alwaysOnTop = true
    @State private var hudPinned = false

    var body: some Scene {
        WindowGroup {
            ContentView(
                camera: camera,
                alwaysOnTop: $alwaysOnTop,
                hudPinned: $hudPinned
            )
            .background(WindowAccessor(alwaysOnTop: alwaysOnTop))
            .frame(minWidth: 320, minHeight: 220)
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 640, height: 420)
        .commands {
            CommandGroup(replacing: .newItem) {}
            CommandMenu("相机控制") {
                Button("切换镜头") { camera.cycleLens() }
                    .keyboardShortcut("t", modifiers: .command)
                Divider()
                Button("放大") { camera.adjustZoom(factor: 1.25) }
                    .keyboardShortcut("+", modifiers: .command)
                Button("缩小") { camera.adjustZoom(factor: 0.8) }
                    .keyboardShortcut("-", modifiers: .command)
                Button("重置缩放与画面") { camera.resetView() }
                    .keyboardShortcut("0", modifiers: .command)
                Divider()
                Button("旋转 90°") { camera.rotateClockwise() }
                    .keyboardShortcut("r", modifiers: .command)
                Button("水平镜像") { camera.toggleMirror() }
                    .keyboardShortcut("m", modifiers: .command)
                Button("锁定 / 解锁曝光对焦") { camera.toggleAEAFLock() }
                    .keyboardShortcut("l", modifiers: .command)
                Button("定格 / 恢复画面") { camera.toggleFreeze() }
                    .keyboardShortcut(.space, modifiers: [])
                Button("保存截图到桌面") { camera.captureSnapshot() }
                    .keyboardShortcut("s", modifiers: .command)
                Divider()
                Toggle("窗口置顶", isOn: $alwaysOnTop)
                    .keyboardShortcut("p", modifiers: .command)
                Toggle("常驻显示工具栏", isOn: $hudPinned)
                    .keyboardShortcut("h", modifiers: .command)
            }
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }
}

struct WindowAccessor: NSViewRepresentable {
    let alwaysOnTop: Bool

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async {
            configure(window: view.window)
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        DispatchQueue.main.async {
            configure(window: nsView.window)
        }
    }

    private func configure(window: NSWindow?) {
        guard let window else { return }
        window.title = "StageCam"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isOpaque = true
        window.backgroundColor = .black
        window.level = alwaysOnTop ? .floating : .normal
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        window.standardWindowButton(.miniaturizeButton)?.isHidden = false
        window.standardWindowButton(.zoomButton)?.isHidden = false
    }
}

struct ContentView: View {
    @ObservedObject var camera: CameraManager
    @Binding var alwaysOnTop: Bool
    @Binding var hudPinned: Bool

    @State private var isHovering = false
    private let zoomPresets: [CGFloat] = [1.0, 1.5, 2.0, 3.0, 5.0]

    private var showHUD: Bool {
        hudPinned || isHovering || !camera.isRunning || camera.devices.isEmpty
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            if camera.authStatus == .authorized && !camera.devices.isEmpty {
                CameraPreviewRepresentable(
                    session: camera.session,
                    zoom: $camera.zoom,
                    panOffset: $camera.panOffset,
                    rotationDegrees: camera.rotationDegrees,
                    isMirrored: camera.isMirrored,
                    fillMode: camera.fillMode,
                    isFrozen: camera.isFrozen,
                    onFocusPoint: { pt in camera.focusAtNormalizedPoint(pt) },
                    onResetView: { camera.resetView() }
                )
                .ignoresSafeArea()
            } else {
                emptyStateView
            }

            // Frozen indicator badge (stays visible even when HUD hides)
            if camera.isFrozen {
                VStack {
                    HStack {
                        Spacer()
                        Label("已定格", systemImage: "snowflake")
                            .font(.system(size: 11, weight: .semibold))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(.ultraThinMaterial, in: Capsule())
                            .foregroundStyle(.cyan)
                            .padding(.top, 12)
                            .padding(.trailing, 14)
                    }
                    Spacer()
                }
                .allowsHitTesting(false)
            }

            // Center Toast
            if let toast = camera.toastMessage {
                VStack {
                    Spacer()
                    Text(toast)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Color.black.opacity(0.72), in: Capsule())
                        .overlay(Capsule().stroke(Color.white.opacity(0.14), lineWidth: 1))
                        .padding(.bottom, showHUD ? 74 : 20)
                }
                .allowsHitTesting(false)
                .transition(.opacity)
            }

            // Hover-reveal Translucent Demo HUD (responsive to narrow PiP widths)
            GeometryReader { proxy in
                let w = proxy.size.width
                VStack(spacing: 0) {
                    topBar(width: w)
                        .padding(.top, 8)
                        .padding(.leading, 76) // Leave breathing room for traffic lights
                        .padding(.trailing, 12)

                    Spacer()

                    bottomDock(width: w)
                        .padding(.horizontal, 12)
                        .padding(.bottom, 12)
                }
                .frame(width: proxy.size.width, height: proxy.size.height)
            }
            .opacity(showHUD ? 1 : 0)
            .animation(.easeInOut(duration: 0.18), value: showHUD)
            .allowsHitTesting(showHUD)
        }
        .onHover { hovering in
            isHovering = hovering
        }
        .animation(.easeInOut(duration: 0.15), value: camera.toastMessage)
    }

    private var emptyStateView: some View {
        VStack(spacing: 12) {
            Image(systemName: "iphone.rear.camera")
                .font(.system(size: 38, weight: .light))
                .foregroundStyle(.white.opacity(0.75))
            Text(camera.statusMessage)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(.white.opacity(0.85))
                .multilineTextAlignment(.center)
                .frame(maxWidth: 320)
            HStack(spacing: 10) {
                Button("重新扫描相机") {
                    camera.requestAccessAndStart()
                }
                .buttonStyle(.borderedProminent)
                if camera.authStatus == .denied || camera.authStatus == .restricted {
                    Button("打开系统相机设置") {
                        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Camera") {
                            NSWorkspace.shared.open(url)
                        }
                    }
                    .buttonStyle(.bordered)
                }
            }
        }
        .padding(24)
    }

    private func hudPillBackground() -> some View {
        Capsule()
            .fill(.ultraThinMaterial)
            .overlay(Capsule().fill(Color.black.opacity(0.46)))
            .overlay(Capsule().stroke(Color.white.opacity(0.18), lineWidth: 1))
    }

    private func hudCircleBackground() -> some View {
        Circle()
            .fill(.ultraThinMaterial)
            .overlay(Circle().fill(Color.black.opacity(0.46)))
            .overlay(Circle().stroke(Color.white.opacity(0.18), lineWidth: 1))
    }

    private func topBar(width: CGFloat) -> some View {
        let compactTop = width < 480
        return HStack(spacing: 6) {
            // Camera & Lens Menu (iPhone Continuity Camera / Desk View / Mac / External)
            Menu {
                ForEach(camera.devices) { item in
                    Button {
                        camera.selectDevice(id: item.id)
                    } label: {
                        HStack {
                            Image(systemName: item.sfSymbol)
                            Text("\(item.name) · \(item.shortTag)")
                            if item.id == camera.selectedDeviceID {
                                Image(systemName: "checkmark")
                            }
                        }
                    }
                }
                Divider()
                Button("刷新可用相机") {
                    camera.refreshDevices(autoPreferContinuity: true)
                }
            } label: {
                let current = camera.devices.first(where: { $0.id == camera.selectedDeviceID })
                HStack(spacing: 5) {
                    Circle()
                        .fill(camera.isRunning ? Color.green : Color.orange)
                        .frame(width: 7, height: 7)
                    Image(systemName: current?.sfSymbol ?? "video")
                        .font(.system(size: 11, weight: .semibold))
                    Text(current?.name ?? "选择相机")
                        .font(.system(size: 12, weight: .medium))
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .frame(maxWidth: compactTop ? 96 : 164, alignment: .leading)
                    Image(systemName: "chevron.down")
                        .font(.system(size: 9, weight: .bold))
                        .opacity(0.75)
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 10)
                .frame(height: 28)
                .background(hudPillBackground())
                .contentShape(Capsule())
            }
            .menuStyle(.button)
            .buttonStyle(.plain)
            .menuIndicator(.hidden)
            .fixedSize()

            // Quick Switch Lens Button (cycles iPhone Main <-> Desk View Ultra-Wide <-> Built-in)
            if camera.devices.count > 1 {
                Button {
                    camera.cycleLens()
                } label: {
                    Image(systemName: "arrow.triangle.2.circlepath.camera")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 28, height: 28)
                        .background(hudCircleBackground())
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .help("快速切换镜头 (⌘T)")
            }

            // Resolution / FPS format picker
            if !camera.formatOptions.isEmpty && width >= 400 {
                Menu {
                    ForEach(camera.formatOptions) { fmt in
                        Button {
                            camera.selectFormat(id: fmt.id)
                        } label: {
                            HStack {
                                Text(fmt.label)
                                if fmt.id == camera.selectedFormatID {
                                    Image(systemName: "checkmark")
                                }
                            }
                        }
                    }
                } label: {
                    let curFmt = camera.formatOptions.first(where: { $0.id == camera.selectedFormatID })
                    HStack(spacing: 4) {
                        Text(curFmt?.shortBadge ?? "格式")
                            .font(.system(size: 11, weight: .semibold, design: .monospaced))
                            .lineLimit(1)
                        Image(systemName: "chevron.down")
                            .font(.system(size: 8.5, weight: .bold))
                            .opacity(0.75)
                    }
                    .foregroundStyle(.white.opacity(0.95))
                    .padding(.horizontal, 9)
                    .frame(height: 28)
                    .background(hudPillBackground())
                    .contentShape(Capsule())
                }
                .menuStyle(.button)
                .buttonStyle(.plain)
                .menuIndicator(.hidden)
                .fixedSize()
                .help("切换分辨率与帧率（4K 裁切缩放最清晰）")
            }

            Spacer(minLength: 4)

            // Always-on-Top Pin Toggle
            Button {
                alwaysOnTop.toggle()
                camera.showToast(alwaysOnTop ? "窗口已置顶" : "已取消窗口置顶")
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: alwaysOnTop ? "pin.fill" : "pin.slash")
                        .font(.system(size: 11, weight: .semibold))
                    if !compactTop {
                        Text(alwaysOnTop ? "已置顶" : "置顶")
                            .font(.system(size: 11, weight: .semibold))
                            .lineLimit(1)
                    }
                }
                .foregroundStyle(alwaysOnTop ? Color.black : Color.white)
                .padding(.horizontal, compactTop ? 0 : 10)
                .frame(minWidth: 28, minHeight: 28, maxHeight: 28)
                .background {
                    if alwaysOnTop {
                        Capsule().fill(Color.yellow)
                    } else {
                        hudPillBackground()
                    }
                }
                .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .fixedSize()
            .help("窗口置顶 (⌘P)")

            // Keep HUD visible toggle
            Button {
                hudPinned.toggle()
            } label: {
                Image(systemName: hudPinned ? "eye.fill" : "eye.slash")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(hudPinned ? .cyan : .white.opacity(0.9))
                    .frame(width: 28, height: 28)
                    .background(hudCircleBackground())
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .help(hudPinned ? "工具栏常驻（点击改为悬停显示）" : "鼠标移出自动隐藏工具栏（点击常驻）")
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func bottomDock(width: CGFloat) -> some View {
        let showPresetStrip = width >= 660
        let showSlider = width >= 430
        let sliderWidth: CGFloat = width >= 540 ? 86 : 62

        return HStack(spacing: 8) {
            if showPresetStrip {
                // Full Zoom preset pills (wide window)
                HStack(spacing: 2) {
                    ForEach(zoomPresets, id: \.self) { z in
                        let active = abs(camera.zoom - z) < 0.08
                        Button {
                            withAnimation(.easeOut(duration: 0.15)) {
                                camera.setZoom(z)
                            }
                        } label: {
                            Text(z == floor(z) ? "\(Int(z))×" : String(format: "%.1f×", z))
                                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                                .lineLimit(1)
                                .fixedSize()
                                .foregroundStyle(active ? .black : .white.opacity(0.9))
                                .padding(.horizontal, 7)
                                .padding(.vertical, 4)
                                .background(active ? Color.white : Color.clear, in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(3)
                .background(Color.white.opacity(0.12), in: Capsule())
                .fixedSize()
            }

            // Smooth Zoom Slider + clickable preset readout menu
            HStack(spacing: 5) {
                if showSlider {
                    Image(systemName: "minus.magnifyingglass")
                        .font(.system(size: 10.5))
                        .foregroundStyle(.white.opacity(0.75))
                    Slider(
                        value: Binding(
                            get: { Double(camera.zoom) },
                            set: { camera.setZoom(CGFloat($0)) }
                        ),
                        in: 1.0...8.0
                    )
                    .controlSize(.mini)
                    .frame(width: sliderWidth)
                }

                Menu {
                    ForEach(zoomPresets, id: \.self) { z in
                        Button {
                            withAnimation(.easeOut(duration: 0.15)) {
                                camera.setZoom(z)
                            }
                        } label: {
                            HStack {
                                Text(z == floor(z) ? "\(Int(z)).0×" : String(format: "%.1f×", z))
                                if abs(camera.zoom - z) < 0.08 {
                                    Image(systemName: "checkmark")
                                }
                            }
                        }
                    }
                    Divider()
                    Button("重置缩放与画面 (⌘0)") {
                        camera.resetView()
                    }
                } label: {
                    Text(String(format: "%.1f×", camera.zoom))
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .lineLimit(1)
                        .fixedSize()
                        .foregroundStyle(.white)
                        .padding(.horizontal, showPresetStrip ? 2 : 7)
                        .padding(.vertical, showPresetStrip ? 0 : 4)
                        .background(
                            showPresetStrip ? Color.clear : Color.white.opacity(0.14),
                            in: Capsule()
                        )
                        .contentShape(Capsule())
                }
                .menuStyle(.button)
                .buttonStyle(.plain)
                .menuIndicator(.hidden)
                .fixedSize()
                .help("点击选择快捷变焦焦段")
            }

            Divider()
                .frame(height: 16)
                .overlay(Color.white.opacity(0.22))

            // Optical / Demo tools
            HStack(spacing: 4) {
                dockIcon("rotate.right", active: camera.rotationDegrees != 0, help: "旋转 90° (⌘R)") {
                    camera.rotateClockwise()
                }
                dockIcon("arrow.left.and.right.righttriangle.left.righttriangle.right", active: camera.isMirrored, help: "水平镜像 (⌘M)") {
                    camera.toggleMirror()
                }
                dockIcon(camera.fillMode ? "rectangle.arrowtriangle.2.outward" : "rectangle.arrowtriangle.2.inward", active: false, help: camera.fillMode ? "当前：铺满裁切（点击切换完整画面）" : "当前：完整画面（点击切换铺满）") {
                    camera.fillMode.toggle()
                }
                dockIcon(camera.isLockedAEAF ? "lock.fill" : "lock.open", active: camera.isLockedAEAF, help: "锁定/解锁自动对焦与曝光 (⌘L，拍屏幕防呼吸)") {
                    camera.toggleAEAFLock()
                }
                if camera.supportsCenterStage && width >= 460 {
                    dockIcon("person.fill.viewfinder", active: camera.centerStageEnabled, help: "人物居中开关（关闭可固定拍硬件）") {
                        camera.toggleCenterStage()
                    }
                }
                dockIcon("snowflake", active: camera.isFrozen, help: "定格画面 (Space)") {
                    camera.toggleFreeze()
                }
                dockIcon("camera.shutter.button", active: false, help: "保存截图到桌面 (⌘S)") {
                    camera.captureSnapshot()
                }
                if (camera.zoom > 1.01 || camera.rotationDegrees != 0 || camera.isMirrored) && width >= 460 {
                    dockIcon("arrow.counterclockwise", active: false, help: "复位缩放与角度 (⌘0)") {
                        camera.resetView()
                    }
                }
            }
            .fixedSize()
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(hudPillBackground())
        .shadow(color: .black.opacity(0.45), radius: 14, y: 6)
        .fixedSize()
    }

    private func dockIcon(_ symbol: String, active: Bool, help: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(active ? Color.black : Color.white.opacity(0.9))
                .frame(width: 26, height: 26)
                .background(active ? Color.cyan : Color.white.opacity(0.08), in: Circle())
        }
        .buttonStyle(.plain)
        .help(help)
    }
}
