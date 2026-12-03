// orca-awake: keep the Mac awake via Amphetamine while Orca runs. Event-based:
// wakes only when an app launches/quits or the power source changes.
//   Orca running + on AC      -> indefinite session
//   Orca running + on battery -> one 2-hour session (Amphetamine ends it itself)
//   Orca not running          -> end the session
// Sessions use closed-display mode (awake with lid shut, display may sleep).
// Acts only on state changes, so a session you end by hand stays ended.
// Installed by `setup.sh --orca-awake` (macOS, opt-in): compiled to ~/.local/bin/orca-awake
// and kept running by the launchd agent ~/Library/LaunchAgents/dev-setup.orca-awake.plist.
import AppKit
import IOKit.ps

let orcaID = "com.stablyai.orca", amphID = "com.if.Amphetamine"
var last = "none"

func running(_ id: String) -> Bool {
    !NSRunningApplication.runningApplications(withBundleIdentifier: id).isEmpty
}

func onAC() -> Bool {
    let src = IOPSGetProvidingPowerSourceType(nil)?.takeRetainedValue() as String?
    return src == kIOPMACPowerKey
}

func amphetamine(_ lines: [String]) -> Bool {
    let p = Process()
    p.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
    p.arguments = lines.flatMap { ["-e", $0 == "delay 1" ? $0 : "tell application \"Amphetamine\" to \($0)"] }
    do { try p.run() } catch { return false }
    p.waitUntilExit()
    return p.terminationStatus == 0
}

func update() {
    guard running(amphID) else { return }   // don't launch Amphetamine if it's quit
    let now = !running(orcaID) ? "none" : (onAC() ? "ac" : "battery")
    guard now != last else { return }
    let ok: Bool
    switch now {
    case "ac":
        ok = amphetamine(["start new session with options {duration:0, interval:0, displaySleepAllowed:true}",
                          // a new session inherits closed-display mode as already on, so
                          // "enable" alone is a no-op and Amphetamine never runs
                          // `pmset disablesleep 1`; toggling forces it (seen 2026-12-03)
                          "disable closed display mode", "delay 1", "enable closed display mode"])
    case "battery":
        ok = amphetamine(["start new session with options {duration:2, interval:hours, displaySleepAllowed:true}",
                          "disable closed display mode", "delay 1", "enable closed display mode"])
    default:
        ok = amphetamine(["end session"])
    }
    if ok {
        print("\(Date()) \(last) -> \(now)")
        last = now
    }
}

let nc = NSWorkspace.shared.notificationCenter
for name in [NSWorkspace.didLaunchApplicationNotification, NSWorkspace.didTerminateApplicationNotification] {
    nc.addObserver(forName: name, object: nil, queue: .main) { note in
        let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
        if [orcaID, amphID].contains(app?.bundleIdentifier ?? "") { update() }
    }
}
if let src = IOPSNotificationCreateRunLoopSource({ _ in update() }, nil)?.takeRetainedValue() {
    CFRunLoopAddSource(CFRunLoopGetMain(), src, .defaultMode)
}
setvbuf(stdout, nil, _IOLBF, 0)
update()
RunLoop.main.run()
