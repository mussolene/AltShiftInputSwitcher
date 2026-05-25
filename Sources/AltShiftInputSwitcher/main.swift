import ApplicationServices
import AppKit
import Carbon
import Foundation
import ServiceManagement

private let triggerMask: CGEventFlags = [.maskAlternate, .maskShift]
private let modifierMask: CGEventFlags = [.maskAlternate, .maskShift, .maskControl, .maskCommand]
private var triggerIsDown = false
private var pendingSwitch = false
private var chordCancelled = false
private var bypassingTrigger = false
private var lastSwitch = Date.distantPast
private var canSuppressTrigger = false
private let suppressTrigger = !CommandLine.arguments.contains("--listen-only")
private let bundleID = "com.maxon.AltShiftInputSwitcher"
private let remoteDesktopBundleIDs: Set<String> = [
    "com.microsoft.rdc.macos",
    "com.microsoft.rdc.osx",
    "com.microsoft.rdc.osx.beta",
]
private var appController: AppController?
private var eventTap: CFMachPort?
private var eventTapRunLoopSource: CFRunLoopSource?

private func log(_ message: String) {
    NSLog("AltShiftInputSwitcher: %@", message)
}

private func sourceProperty<T>(_ source: TISInputSource, _ key: CFString, as type: T.Type) -> T? {
    guard let rawValue = TISGetInputSourceProperty(source, key) else {
        return nil
    }

    return unsafeBitCast(rawValue, to: T.self)
}

private func sourceID(_ source: TISInputSource) -> String? {
    sourceProperty(source, kTISPropertyInputSourceID, as: CFString.self) as String?
}

private func sourceName(_ source: TISInputSource) -> String {
    (sourceProperty(source, kTISPropertyLocalizedName, as: CFString.self) as String?) ?? "<unknown>"
}

private func keyboardSources() -> [TISInputSource] {
    let filter: [String: Any] = [
        kTISPropertyInputSourceCategory as String: kTISCategoryKeyboardInputSource!,
        kTISPropertyInputSourceIsSelectCapable as String: true,
    ]

    guard let sources = TISCreateInputSourceList(filter as CFDictionary, false)?.takeRetainedValue() as? [TISInputSource] else {
        return []
    }

    return sources
}

private func switchToNextInputSource() {
    let now = Date()
    guard now.timeIntervalSince(lastSwitch) > 0.25 else {
        return
    }

    let sources = keyboardSources()
    guard sources.count > 1 else {
        return
    }

    guard let current = TISCopyCurrentKeyboardInputSource()?.takeRetainedValue(),
          let currentID = sourceID(current) else {
        return
    }

    let currentIndex = sources.firstIndex { sourceID($0) == currentID } ?? -1
    let next = sources[(currentIndex + 1 + sources.count) % sources.count]
    let status = TISSelectInputSource(next)

    if status == noErr {
        lastSwitch = now
    } else {
        log("TISSelectInputSource failed with status \(status)")
    }
}

private func isRemoteDesktopActive() -> Bool {
    guard let app = NSWorkspace.shared.frontmostApplication else {
        return false
    }

    if let bundleIdentifier = app.bundleIdentifier,
       remoteDesktopBundleIDs.contains(bundleIdentifier) || bundleIdentifier.localizedCaseInsensitiveContains("rdc") {
        return true
    }

    guard let appName = app.localizedName else {
        return false
    }

    return appName.localizedCaseInsensitiveContains("Remote Desktop") ||
        appName.localizedCaseInsensitiveContains("Windows App")
}

private func launchAgentURL() -> URL {
    FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/LaunchAgents/\(bundleID).plist")
}

private func runLaunchctl(_ arguments: [String]) {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/bin/launchctl")
    process.arguments = arguments

    do {
        try process.run()
        process.waitUntilExit()
    } catch {
        log("launchctl \(arguments.joined(separator: " ")) failed: \(error)")
    }
}

private func installLaunchAgent() {
    if #available(macOS 13.0, *) {
        do {
            try SMAppService.mainApp.register()
            return
        } catch {
            log("SMAppService register failed, falling back to LaunchAgent: \(error)")
        }
    }

    let bundlePath = Bundle.main.bundlePath
    let plistURL = launchAgentURL()
    let plist: [String: Any] = [
        "Label": bundleID,
        "ProgramArguments": ["/usr/bin/open", "-gj", bundlePath],
        "RunAtLoad": true,
    ]

    do {
        try FileManager.default.createDirectory(
            at: plistURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        let data = try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0)
        try data.write(to: plistURL, options: .atomic)
        runLaunchctl(["bootout", "gui/\(getuid())", plistURL.path])
        runLaunchctl(["bootstrap", "gui/\(getuid())", plistURL.path])
    } catch {
        log("cannot install LaunchAgent: \(error)")
    }
}

private func removeLaunchAgent() {
    if #available(macOS 13.0, *) {
        do {
            try SMAppService.mainApp.unregister()
        } catch {
            log("SMAppService unregister failed: \(error)")
        }
    }

    let plistURL = launchAgentURL()
    runLaunchctl(["bootout", "gui/\(getuid())", plistURL.path])
    try? FileManager.default.removeItem(at: plistURL)
}

private func isLaunchAgentInstalled() -> Bool {
    if #available(macOS 13.0, *) {
        return SMAppService.mainApp.status == .enabled
    }

    FileManager.default.fileExists(atPath: launchAgentURL().path)
}

private func hasInputMonitoringAccess() -> Bool {
    CGPreflightListenEventAccess()
}

private func hasAccessibilityAccess() -> Bool {
    AXIsProcessTrustedWithOptions(nil)
}

private func resetTriggerState() {
    triggerIsDown = false
    pendingSwitch = false
    chordCancelled = false
    bypassingTrigger = false
}

private func removeEventTap() {
    if let runLoopSource = eventTapRunLoopSource {
        CFRunLoopRemoveSource(CFRunLoopGetCurrent(), runLoopSource, .commonModes)
    }

    eventTap = nil
    eventTapRunLoopSource = nil
    canSuppressTrigger = false
    resetTriggerState()
}

private func eventTapStatus() -> String {
    guard let tap = eventTap else {
        return "inactive"
    }

    if !CFMachPortIsValid(tap) {
        return "invalid"
    }

    return CGEvent.tapIsEnabled(tap: tap) ? "active" : "disabled"
}

final class AppController: NSObject {
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let launchAtLoginItem = NSMenuItem(title: "Start at Login", action: #selector(toggleLaunchAtLogin), keyEquivalent: "")
    private var permissionTimer: Timer?

    override init() {
        super.init()

        if let button = statusItem.button {
            button.image = NSImage(systemSymbolName: "keyboard", accessibilityDescription: "AltShiftInputSwitcher")
            button.image?.isTemplate = true
        }

        rebuildMenu()
        permissionTimer = Timer.scheduledTimer(
            timeInterval: 2,
            target: self,
            selector: #selector(refreshPermissions),
            userInfo: nil,
            repeats: true
        )
    }

    private func rebuildMenu() {
        let menu = NSMenu()
        let titleItem = NSMenuItem(title: "AltShiftInputSwitcher", action: nil, keyEquivalent: "")
        titleItem.isEnabled = false
        menu.addItem(titleItem)

        let behaviorItem = NSMenuItem(title: "Option+Shift switches focused system", action: nil, keyEquivalent: "")
        behaviorItem.isEnabled = false
        menu.addItem(behaviorItem)

        let inputStatus = hasInputMonitoringAccess() ? "granted" : "missing"
        let accessibilityStatus = hasAccessibilityAccess() ? "granted" : "missing"
        let inputStatusItem = NSMenuItem(title: "Input Monitoring: \(inputStatus)", action: nil, keyEquivalent: "")
        let accessibilityStatusItem = NSMenuItem(title: "Accessibility: \(accessibilityStatus)", action: nil, keyEquivalent: "")
        inputStatusItem.isEnabled = false
        accessibilityStatusItem.isEnabled = false
        menu.addItem(inputStatusItem)
        menu.addItem(accessibilityStatusItem)

        let listenerStatusItem = NSMenuItem(title: "Keyboard listener: \(eventTapStatus())", action: nil, keyEquivalent: "")
        listenerStatusItem.isEnabled = false
        menu.addItem(listenerStatusItem)

        menu.addItem(NSMenuItem(title: "Request Permissions", action: #selector(requestPermissions), keyEquivalent: ""))
        menu.addItem(.separator())

        launchAtLoginItem.target = self
        launchAtLoginItem.state = isLaunchAgentInstalled() ? .on : .off
        menu.addItem(launchAtLoginItem)

        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Open Input Monitoring Settings", action: #selector(openInputMonitoringSettings), keyEquivalent: ""))
        menu.addItem(NSMenuItem(title: "Open Accessibility Settings", action: #selector(openAccessibilitySettings), keyEquivalent: ""))
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Quit", action: #selector(quit), keyEquivalent: "q"))
        menu.items.forEach { $0.target = $0.target ?? self }
        statusItem.menu = menu
    }

    @objc private func toggleLaunchAtLogin() {
        if isLaunchAgentInstalled() {
            removeLaunchAgent()
        } else {
            installLaunchAgent()
        }

        rebuildMenu()
    }

    @objc private func requestPermissions() {
        _ = CGRequestListenEventAccess()
        let accessibilityOptions = [
            kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true
        ] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(accessibilityOptions)
        _ = setupEventTap()
        rebuildMenu()
    }

    @objc private func refreshPermissions() {
        _ = ensureEventTap()
        rebuildMenu()
    }

    @objc private func openInputMonitoringSettings() {
        openSettings("x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent")
    }

    @objc private func openAccessibilitySettings() {
        openSettings("x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }

    private func openSettings(_ urlString: String) {
        guard let url = URL(string: urlString) else {
            return
        }

        NSWorkspace.shared.open(url)
    }
}

if CommandLine.arguments.contains("--switch-once") {
    switchToNextInputSource()
    exit(0)
}

if CommandLine.arguments.contains("--request-permission") {
    let listenGranted = CGRequestListenEventAccess()
    let accessibilityOptions = [
        kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true
    ] as CFDictionary
    let accessibilityGranted = AXIsProcessTrustedWithOptions(accessibilityOptions)
    log("Input Monitoring request result: \(listenGranted)")
    log("Accessibility request result: \(accessibilityGranted)")
    exit((listenGranted && accessibilityGranted) ? 0 : 2)
}

private let eventMask =
    CGEventMask(1 << CGEventType.flagsChanged.rawValue) |
    CGEventMask(1 << CGEventType.keyDown.rawValue)

private let callback: CGEventTapCallBack = { _, type, event, _ in
    if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
        if let tap = eventTap, CFMachPortIsValid(tap) {
            log("event tap was disabled by macOS; re-enabling")
            CGEvent.tapEnable(tap: tap, enable: true)
            resetTriggerState()
        }

        return Unmanaged.passUnretained(event)
    }

    if type == .keyDown {
        if pendingSwitch {
            chordCancelled = true
        }

        return Unmanaged.passUnretained(event)
    }

    guard type == .flagsChanged else {
        return Unmanaged.passUnretained(event)
    }

    let relevantFlags = event.flags.intersection(modifierMask)
    let pressed = relevantFlags == triggerMask

    if pressed && !triggerIsDown {
        bypassingTrigger = isRemoteDesktopActive()
        pendingSwitch = !bypassingTrigger
        chordCancelled = false
    } else if !pressed && triggerIsDown {
        if pendingSwitch && !chordCancelled && !bypassingTrigger {
            switchToNextInputSource()
            triggerIsDown = pressed
            pendingSwitch = false
            chordCancelled = false
            bypassingTrigger = false

            if canSuppressTrigger {
                return nil
            }
        }

        pendingSwitch = false
        chordCancelled = false
        bypassingTrigger = false
    }

    triggerIsDown = pressed

    return Unmanaged.passUnretained(event)
}

private func ensureEventTap() -> Bool {
    guard let tap = eventTap else {
        return setupEventTap()
    }

    if !CFMachPortIsValid(tap) {
        log("event tap is invalid; recreating")
        removeEventTap()
        return setupEventTap()
    }

    if !CGEvent.tapIsEnabled(tap: tap) {
        log("event tap is disabled; re-enabling")
        CGEvent.tapEnable(tap: tap, enable: true)
        resetTriggerState()
    }

    return true
}

private func setupEventTap() -> Bool {
    if eventTap != nil {
        return ensureEventTap()
    }

    guard hasInputMonitoringAccess() else {
        log("Input Monitoring permission is not granted")
        return false
    }

    canSuppressTrigger = suppressTrigger && hasAccessibilityAccess()
    if suppressTrigger && !canSuppressTrigger {
        log("Accessibility permission is not granted; continuing without shortcut suppression")
    }

    guard let tap = CGEvent.tapCreate(
        tap: .cgSessionEventTap,
        place: .headInsertEventTap,
        options: canSuppressTrigger ? .defaultTap : .listenOnly,
        eventsOfInterest: eventMask,
        callback: callback,
        userInfo: nil
    ) else {
        log("cannot create event tap. Grant Accessibility and Input Monitoring permission to this binary.")
        return false
    }

    let runLoopSource = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
    CFRunLoopAddSource(CFRunLoopGetCurrent(), runLoopSource, .commonModes)
    CGEvent.tapEnable(tap: tap, enable: true)
    eventTap = tap
    eventTapRunLoopSource = runLoopSource
    log("event tap is active")
    return true
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
appController = AppController()
_ = ensureEventTap()
app.run()
