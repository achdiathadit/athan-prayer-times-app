import AppKit
import ServiceManagement
import SwiftUI
import UniformTypeIdentifiers
import UserNotifications

/// Klik pertama langsung bekerja, dan klik kanan membuka menu.
final class CardHost: NSHostingView<CardView> {
    var makeMenu: (() -> NSMenu)?
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func rightMouseDown(with event: NSEvent) {
        if let menu = makeMenu?() { NSMenu.popUpContextMenu(menu, with: event, for: self) }
    }
}

@main
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let model = WidgetModel()
    private var panel: NSPanel!
    private var statusItem: NSStatusItem!
    private let defaults = UserDefaults.standard
    private var alwaysOnTop: Bool { defaults.bool(forKey: "onTop") }

    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        withExtendedLifetime(delegate) { app.run() }
    }

    func applicationDidFinishLaunching(_ n: Notification) {
        // Tidak boleh ditidurkan App Nap: adzan harus berbunyi tepat waktu.
        activity = ProcessInfo.processInfo.beginActivity(options: .userInitiatedAllowingIdleSystemSleep, reason: "Pengingat adzan")

        panel = NSPanel(contentRect: CGRect(origin: .zero, size: model.size),
                        styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.hidesOnDeactivate = false
        panel.title = "Athan + Prayer Times App"
        let host = CardHost(rootView: CardView(model: model))
        host.sizingOptions = [] // ukuran jendela diatur fitPanel()
        host.makeMenu = { [weak self] in
            let menu = NSMenu()
            self?.fill(menu)
            return menu
        }
        panel.contentView = host
        if !panel.setFrameUsingName("card"), let area = NSScreen.main?.visibleFrame {
            panel.setFrameOrigin(CGPoint(x: area.maxX - model.size.width - 24, y: area.maxY - model.size.height - 24))
        }
        fitPanel()
        panel.setFrameAutosaveName("card")
        // Dibuka otomatis saat login: tetap minimize. Dibuka sendiri oleh pengguna: tampilkan kartunya.
        let event = NSAppleEventManager.shared().currentAppleEvent
        let atLogin = event?.paramDescriptor(forKeyword: keyAEPropData)?.enumCodeValue == keyAELaunchedAsLogInItem
        if model.minimized, atLogin || WidgetModel.testOffset != 0 { applyLevel(raised: false) } else { showCard() }

        model.onRingingChange = { [weak self] in
            self?.peek?.cancel()
            self?.applyLevel(raised: $0)
        }
        model.onSizeChange = { [weak self] in self?.fitPanel(keepRight: $0, keepBottom: $1) }
        model.onQuit = { [weak self] in self?.quit() }
        model.onMinimizedChange = { [weak self] in
            guard let self else { return }
            peek?.cancel()
            applyLevel(raised: false)
            updateMenuBar()
        }
        model.onTick = { [weak self] in self?.updateMenuBar() }
        model.requestNotifications()

        // Item baru ditaruh macOS paling kiri, yang di MacBook bernotch bisa tersembunyi bila menu bar penuh.
        // Mulai dari kanan; setelah itu posisi pilihan pengguna (Cmd + tarik) yang dipakai.
        let positionKey = "NSStatusItem Preferred Position athan"
        if defaults.object(forKey: positionKey) == nil { defaults.set(200, forKey: positionKey) }
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.autosaveName = "athan"
        statusItem.button?.font = .monospacedDigitSystemFont(ofSize: NSFont.systemFontSize, weight: .regular)
        updateMenuBar()
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu
    }
    private var activity: NSObjectProtocol?

    /// Menyamakan ukuran jendela dengan ukuran kartu; sisi seberang yang ditarik tetap diam.
    private func fitPanel(keepRight: Bool = false, keepBottom: Bool = false) {
        let size = model.size, old = panel.frame
        panel.setFrame(CGRect(x: keepRight ? old.maxX - size.width : old.minX,
                              y: keepBottom ? old.minY : old.maxY - size.height,
                              width: size.width, height: size.height), display: true)
        panel.invalidateShadow()
    }

    /// Ikon bulan saat kartu tampil, teks hitung mundur saat minimize.
    private func updateMenuBar() {
        guard let button = statusItem?.button else { return }
        let title = model.minimized ? model.menuBarText : ""
        if title.isEmpty == (button.image == nil) {
            button.image = title.isEmpty
                ? NSImage(systemSymbolName: "moon.stars", accessibilityDescription: "Athan + Prayer Times App") : nil
        }
        if button.title != title { button.title = title }
    }

    /// Biasanya menempel di desktop; saat adzan naik ke depan semua jendela.
    private func applyLevel(raised: Bool) {
        panel.level = raised || alwaysOnTop
            ? .floating
            : NSWindow.Level(Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)
        // Saat adzan, kartu juga boleh tampil di atas app yang sedang fullscreen.
        panel.collectionBehavior = raised || alwaysOnTop
            ? [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
            : [.canJoinAllSpaces, .stationary, .ignoresCycle]
        // Saat minimize, kartu hanya muncul selama adzan.
        if model.minimized, !raised { panel.orderOut(nil) }
        else if raised || !panel.isVisible { panel.orderFrontRegardless() }
    }

    /// Ikon app diklik padahal app sudah berjalan.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        showCard()
        return false
    }

    /// Menampilkan kartu di depan selama 10 detik, lalu kembali menempel di desktop.
    @objc private func showCard() {
        if model.minimized { model.minimized = false }
        // Kalau layar tempat kartu dulu berada sudah dilepas, kembalikan ke layar utama.
        if !NSScreen.screens.contains(where: { $0.visibleFrame.intersects(panel.frame) }), let area = NSScreen.main?.visibleFrame {
            panel.setFrameOrigin(CGPoint(x: area.maxX - model.size.width - 24, y: area.maxY - model.size.height - 24))
        }
        applyLevel(raised: true)
        model.callAttention()
        peek?.cancel()
        peek = Task { [weak self] in
            try? await Task.sleep(for: .seconds(10))
            guard !Task.isCancelled, let self else { return }
            applyLevel(raised: model.ringing != nil)
        }
    }
    private var peek: Task<Void, Never>?

    // MARK: Menu

    func menuNeedsUpdate(_ menu: NSMenu) { fill(menu) }

    private func fill(_ menu: NSMenu) {
        menu.removeAllItems()
        func add(_ title: String, _ action: Selector, on: Bool = false, to target: NSMenu? = nil) -> NSMenuItem {
            let i = NSMenuItem(title: title, action: action, keyEquivalent: "")
            i.target = self
            i.state = on ? .on : .off
            (target ?? menu).addItem(i)
            return i
        }
        _ = add("Tampilkan kartu", #selector(showCard))
        if !model.minimized { _ = add("Minimalkan ke menu bar", #selector(minimize)) }
        menu.addItem(.separator())
        let cities = NSMenu()
        for c in City.all { add(c.name, #selector(pickCity), on: c == model.city, to: cities).representedObject = c.name }
        let cityItem = NSMenuItem(title: "Wilayah", action: nil, keyEquivalent: "")
        cityItem.submenu = cities
        menu.addItem(cityItem)
        menu.addItem(.separator())
        _ = add("Bunyikan suara", #selector(toggleSound), on: model.soundOn)
        _ = add("Ingatkan 10 menit sebelumnya", #selector(toggleEarly), on: model.earlyReminder)
        _ = add("Pilih audio adzan…", #selector(pickAudio))
        _ = model.soundPlaying ? add("Hentikan suara", #selector(stopTest)) : add("Coba suara", #selector(testSound))
        menu.addItem(.separator())
        let sizes = NSMenu()
        for (name, size) in CardLayout.presets {
            add(name, #selector(pickSize), on: model.size == size, to: sizes).representedObject = NSValue(size: size)
        }
        let sizeItem = NSMenuItem(title: "Ukuran", action: nil, keyEquivalent: "")
        sizeItem.submenu = sizes
        menu.addItem(sizeItem)
        _ = add("Selalu di depan jendela lain", #selector(toggleOnTop), on: alwaysOnTop)
        _ = add("Buka saat login", #selector(toggleLogin), on: SMAppService.mainApp.status == .enabled)
        if model.notificationsDenied {
            _ = add("Notifikasi mati. Buka Pengaturan…", #selector(openNotificationSettings))
        }
        menu.addItem(.separator())
        _ = add("Keluar", #selector(quit))
        Task { await model.refreshPermission() }
    }

    @objc private func pickCity(_ s: NSMenuItem) {
        if let c = City.all.first(where: { $0.name == s.representedObject as? String }) { model.city = c }
    }
    @objc private func pickSize(_ s: NSMenuItem) {
        if let value = s.representedObject as? NSValue { model.resize(to: value.sizeValue) }
    }
    @objc private func minimize() { model.minimized = true }
    @objc private func toggleSound() { model.soundOn.toggle() }
    @objc private func toggleEarly() { model.earlyReminder.toggle() }
    @objc private func testSound() { model.playSound() }
    @objc private func stopTest() { model.stopSound() }
    @objc private func toggleOnTop() {
        defaults.set(!alwaysOnTop, forKey: "onTop")
        applyLevel(raised: model.ringing != nil)
    }
    @objc private func toggleLogin() {
        do {
            if SMAppService.mainApp.status == .enabled { try SMAppService.mainApp.unregister() }
            else { try SMAppService.mainApp.register() }
        } catch { show("Pengaturan login belum bisa diubah", error) }
    }
    @objc private func pickAudio() {
        NSApp.activate(ignoringOtherApps: true)
        let open = NSOpenPanel()
        open.allowedContentTypes = [.audio]
        open.message = "Pilih rekaman adzan (MP3, M4A, WAV, atau AIFF)"
        guard open.runModal() == .OK, let url = open.url else { return }
        do { try model.useAdzan(from: url) } catch { show("Audio ini tidak bisa diputar. Coba berkas lain.", error) }
    }
    @objc private func openNotificationSettings() {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension")!)
    }
    @objc private func quit() {
        // Setelah keluar, jangan ada notifikasi titipan yang masih muncul.
        if WidgetModel.testOffset == 0 { UNUserNotificationCenter.current().removeAllPendingNotificationRequests() }
        NSApp.terminate(nil)
    }
    private func show(_ title: String, _ error: Error) {
        NSApp.activate(ignoringOtherApps: true)
        let a = NSAlert()
        a.messageText = title
        a.informativeText = error.localizedDescription
        a.runModal()
    }
}
