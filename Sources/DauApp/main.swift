import AppKit
import ApplicationServices
import DauEngine

// Dấu runs in the menu bar and types for every application. Watching the keyboard needs
// Accessibility access: ask once, then keep trying until it is granted.
let app = NSApplication.shared
app.setActivationPolicy(.accessory)

let modes = Modes.shared
modes.activate(app: NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? "")

let prompt = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
_ = AXIsProcessTrustedWithOptions([prompt: true] as CFDictionary)

if !Typist.shared.start() {
    modes.waiting = true
    Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { timer in
        if Typist.shared.start() {
            timer.invalidate()
            Modes.shared.waiting = false
        }
    }
}
// The key log never outlives the app.
NotificationCenter.default.addObserver(
    forName: NSApplication.willTerminateNotification, object: nil, queue: .main
) { _ in Log.shared.set(false) }
app.run()
