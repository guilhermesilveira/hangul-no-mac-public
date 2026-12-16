import AppKit
import ApplicationServices
import SwiftUI
import HangulCore

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate, NSWindowDelegate {
    private let preferences = Preferences()
    private lazy var coach = Coach(preferences)
    private var statusItem: NSStatusItem!
    private var window: NSWindow?
    private var trustTimer: Timer?

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        let menu = NSMenu()
        menu.delegate = self
        menuNeedsUpdate(menu)
        statusItem.menu = menu
        preferences.onChange = { [weak self] in self?.refresh() }
        preferences.onPermission = { [weak self] in self?.requestPermission() }
        preferences.onCheck = { [weak self] in self?.checkTrust() }
        preferences.trusted = AXIsProcessTrusted()
        coach.start()
        refresh()
        scheduleTrustCheck()
        if !preferences.trusted || !UserDefaults.standard.bool(forKey: "welcome-shown") {
            showWindow()
            UserDefaults.standard.set(true, forKey: "welcome-shown")
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        trustTimer?.invalidate()
        coach.stop()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showWindow()
        return true
    }

    private func scheduleTrustCheck() {
        trustTimer?.invalidate()
        let interval: TimeInterval = preferences.trusted ? 15 : 2
        let timer = Timer(timeInterval: interval, repeats: true) { [weak self] _ in self?.checkTrust() }
        timer.tolerance = interval / 4
        RunLoop.main.add(timer, forMode: .common)
        trustTimer = timer
    }

    private func checkTrust() {
        let trusted = AXIsProcessTrusted()
        guard trusted != preferences.trusted else { return }
        preferences.trusted = trusted
        refresh()
        scheduleTrustCheck()
    }

    private func requestPermission() {
        // Only this explicit user action may request a system permission.
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        _ = AXIsProcessTrustedWithOptions([key: true] as CFDictionary)
        checkTrust()
    }

    private func refresh() {
        statusItem.button?.title = "한"
        statusItem.button?.font = .systemFont(ofSize: 15, weight: .bold)
        statusItem.button?.appearsDisabled = preferences.paused || !preferences.trusted
        statusItem.button?.toolTip = "Hangul no Mac"
        statusItem.button?.setAccessibilityLabel("Hangul no Mac")
        coach.refresh()
    }

    func menuWillOpen(_ menu: NSMenu) {
        coach.statusMenu(true)
        checkTrust()
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        func add(_ title: String, _ action: Selector?, key: String = "", checked: Bool = false) {
            let entry = NSMenuItem(title: title, action: action, keyEquivalent: key)
            entry.target = self
            entry.state = checked ? .on : .off
            menu.addItem(entry)
        }
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
        add("Hangul no Mac \(version)", nil)
        if !preferences.trusted { add("Falta permitir Acessibilidade", nil) }
        add(preferences.trusted ? "Ajustes e palavras…" : "Como ativar…", #selector(showWindow), key: ",")
        add(preferences.paused ? "Retomar etiquetas" : "Pausar etiquetas", #selector(pause))
        if preferences.trusted && !preferences.paused && !preferences.menusOnly {
            add("Sugerir agora", #selector(suggestNow))
        }
        menu.addItem(.separator())
        add("Apenas menus", #selector(toggleMenus), checked: preferences.menusOnly)
        add("Sugerir ao apontar e clicar", #selector(toggleExtra), checked: preferences.extra)
        add("Sugerir ao trocar de app", #selector(toggleSwitch), checked: preferences.onSwitch)
        add("Renovar a cada \(preferences.interval) s", #selector(toggleDiscovery), checked: preferences.discovery)
        add("Coreano sobre o texto conhecido", #selector(toggleInline), checked: preferences.inline)
        if let last = preferences.last {
            menu.addItem(.separator())
            add("\(last.original)   ·   \(last.korean)", nil)
            add("Quero mais ajuda com esta palavra", #selector(easier))
        }
        menu.addItem(.separator())
        add("Sair do Hangul no Mac", #selector(quit), key: "q")
    }

    func menuDidClose(_ menu: NSMenu) { coach.statusMenu(false) }

    @objc private func pause() { preferences.paused.toggle() }
    @objc private func toggleMenus() { preferences.menusOnly.toggle() }
    @objc private func suggestNow() {
        DispatchQueue.main.async { [weak self] in self?.coach.suggestNow() }
    }
    @objc private func toggleExtra() { preferences.extra.toggle() }
    @objc private func toggleSwitch() { preferences.onSwitch.toggle() }
    @objc private func toggleDiscovery() { preferences.discovery.toggle() }
    @objc private func toggleInline() { preferences.inline.toggle() }
    @objc private func easier() {
        if let last = preferences.last { preferences.onMove?(last.id, .introduction) }
    }
    @objc private func quit() { NSApp.terminate(nil) }

    @objc private func showWindow() {
        if window == nil {
            let host = NSHostingController(rootView: SettingsView(preferences: preferences))
            let panel = NSWindow(contentViewController: host)
            panel.delegate = self
            panel.title = "Hangul no Mac"
            panel.styleMask = [.titled, .closable, .miniaturizable, .resizable]
            panel.isReleasedWhenClosed = false
            panel.setContentSize(NSSize(width: 620, height: 570))
            panel.contentMinSize = NSSize(width: 525, height: 435)
            panel.center()
            window = panel
        }
        if #available(macOS 14.0, *) { NSApp.activate() }
        else { NSApp.activate(ignoringOtherApps: true) }
        window?.makeKeyAndOrderFront(nil)
    }

    func windowWillClose(_ notification: Notification) {
        // No hidden SwiftUI list responding to every exposure while working.
        window = nil
    }
}
