import AppKit
import ApplicationServices
import DauEngine

// `Dau --bench [rounds]` times the handling of a key and checks the events it makes, then
// leaves: no tap, no menu bar item, nothing sent.
if let flag = CommandLine.arguments.firstIndex(of: "--bench") {
    let rounds = CommandLine.arguments.dropFirst(flag + 1).first.flatMap { Int($0) } ?? 200
    exit(Typist.bench(rounds: max(1, rounds)) ? 0 : 1)
}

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
// A plain `kill` (the installer, a logout) is an ordinary quit, with the same clean-up.
signal(SIGTERM, SIG_IGN)
let stop = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .main)
stop.setEventHandler { NSApp.terminate(nil) }
stop.resume()
app.run()
