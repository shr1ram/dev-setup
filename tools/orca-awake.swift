// orca-awake: keep the Mac awake via Amphetamine while Orca runs. Event-based:
// wakes only when an app launches/quits or the power source changes.
//   Orca running + on AC      -> indefinite session
//   Orca running + on battery -> one 2-hour session (Amphetamine ends it itself)
//   Orca not running          -> end the session, if it's one we started
// Sessions use closed-display mode (awake with lid shut, display may sleep).
// Acts only on state changes, so a session you end by hand stays ended, and a session
// you started yourself is left alone. State is saved to ~/.local/state/orca-awake so a
// restart (e.g. re-running the installer) doesn't forget it; a reboot resets it.
// Installed by `setup.sh --orca-awake` (macOS, opt-in): compiled to ~/.local/bin/orca-awake
// and kept running by the launchd agent ~/Library/LaunchAgents/dev-setup.orca-awake.plist.
import AppKit
import IOKit.ps

let orcaID = "com.stablyai.orca", amphID = "com.if.Amphetamine"
let stateURL = FileManager.default.homeDirectoryForCurrentUser
    .appendingPathComponent(".local/state/orca-awake")

var last = "none"    // state we last acted on: none | ac | battery
var owned = false    // whether the current Amphetamine session is one we started

func bootTime() -> Int {
    var tv = timeval(), size = MemoryLayout<timeval>.size
    sysctlbyname("kern.boottime", &tv, &size, nil, 0)
    return tv.tv_sec
}

func save() {
    try? FileManager.default.createDirectory(at: stateURL.deletingLastPathComponent(),
                                             withIntermediateDirectories: true)
    try? "\(last) \(owned) \(bootTime())\n".write(to: stateURL, atomically: true, encoding: .utf8)
}

func load() {
    let parts = ((try? String(contentsOf: stateURL, encoding: .utf8)) ?? "")
        .split(separator: " ").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
    // Only trust state saved during this boot; after a reboot there is no session.
    guard parts.count == 3, Int(parts[2]) == bootTime() else { return }
    last = parts[0]
    owned = parts[1] == "true"
}

func running(_ id: String) -> Bool {
    !NSRunningApplication.runningApplications(withBundleIdentifier: id).isEmpty
}

func onAC() -> Bool {
    let src = IOPSGetProvidingPowerSourceType(nil)?.takeRetainedValue() as String?
    return src == kIOPMACPowerKey
}

// Runs each line as `tell application "Amphetamine" to <line>` ("delay 1" runs as is).
// Returns osascript's output, or nil if it failed.
func amphetamine(_ lines: [String]) -> String? {
    let p = Process(), out = Pipe()
    p.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
    p.arguments = lines.flatMap { ["-e", $0 == "delay 1" ? $0 : "tell application \"Amphetamine\" to \($0)"] }
    p.standardOutput = out
    do { try p.run() } catch { return nil }
    let data = out.fileHandleForReading.readDataToEndOfFile()
    p.waitUntilExit()
    guard p.terminationStatus == 0 else { return nil }
    return String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
}

func sessionActive() -> Bool { amphetamine(["session is active"]) == "true" }

func update() {
    guard running(amphID) else {
        // Quitting Amphetamine ends its session; forget ours so a relaunch starts a new one.
        if last != "none" || owned { last = "none"; owned = false; save() }
        return
    }
    let now = !running(orcaID) ? "none" : (onAC() ? "ac" : "battery")
    guard now != last else { return }

    var note = ""
    if now == "none" {
        if owned && sessionActive() {
            guard amphetamine(["end session"]) != nil else { return }
        }
        owned = false
    } else if sessionActive() && !owned {
        note = " (a session you started is running; leaving it alone)"
    } else {
        let opts = now == "ac" ? "{duration:0, interval:0, displaySleepAllowed:true}"
                               : "{duration:2, interval:hours, displaySleepAllowed:true}"
        // A new session inherits closed-display mode as already on, so "enable" alone is a
        // no-op and Amphetamine never runs `pmset disablesleep 1`; toggling forces it
        // (seen 2026-12-03).
        guard amphetamine(["start new session with options \(opts)", "disable closed display mode",
                           "delay 1", "enable closed display mode"]) != nil else { return }
        owned = true
    }
    print("\(Date()) \(last) -> \(now)\(note)")
    last = now
    save()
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
load()
update()
RunLoop.main.run()
