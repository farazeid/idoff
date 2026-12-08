// idoff — disable/enable the MacBook's built-in display using the private
// CoreGraphics call CGSConfigureDisplayEnabled (same trick used by DisableMonitor/BetterDisplay).
// Changes are session-scoped: a reboot/logout always brings the built-in display back.
import CoreGraphics
import Foundation

@_silgen_name("CGSConfigureDisplayEnabled")
func CGSConfigureDisplayEnabled(_ config: CGDisplayConfigRef, _ display: CGDirectDisplayID, _ enabled: Bool) -> CGError

@_silgen_name("CGSCopyDisplayInfoDictionary")
func CGSCopyDisplayInfoDictionary(_ display: CGDirectDisplayID) -> Unmanaged<CFDictionary>?

let cache = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".idoff-builtin-id")

func displays(_ online: Bool) -> [CGDirectDisplayID] {
    var ids = [CGDirectDisplayID](repeating: 0, count: 16)
    var n: UInt32 = 0
    if online { CGGetOnlineDisplayList(16, &ids, &n) } else { CGGetActiveDisplayList(16, &ids, &n) }
    return Array(ids.prefix(Int(n)))
}

func builtinID() -> CGDirectDisplayID? {
    if let id = displays(true).first(where: { CGDisplayIsBuiltin($0) != 0 }) {
        try? String(id).write(to: cache, atomically: true, encoding: .utf8)
        return id
    }
    // Once disabled the built-in may vanish from the online list; fall back to the cached ID.
    return (try? String(contentsOf: cache, encoding: .utf8)).flatMap { UInt32($0.trimmingCharacters(in: .whitespacesAndNewlines)) }
}

// A virtual display can report a valid vendor and physical size. Require macOS to identify the
// display as physical before turning off the built-in screen.
func isRealExternal(_ id: CGDirectDisplayID) -> Bool {
    let vendor = CGDisplayVendorNumber(id)
    guard CGDisplayIsBuiltin(id) == 0, CGDisplayIsOnline(id) != 0,
          vendor != 0, vendor != 0xFFFFFFFF, vendor != 0x756E6B6E, // "unkn"
          CGDisplayScreenSize(id).width > 0,
          let info = CGSCopyDisplayInfoDictionary(id)?.takeRetainedValue() as NSDictionary? else {
        return false
    }
    return (info["kCGDisplayIsVirtualDevice"] as? Bool) == false
}

func externalActive() -> Bool { displays(true).contains(where: isRealExternal) }
func builtinActive() -> Bool { displays(false).contains { CGDisplayIsBuiltin($0) != 0 } }

@discardableResult
func setBuiltin(_ enabled: Bool) -> Bool {
    guard let id = builtinID() else { fputs("built-in display not found\n", stderr); return false }
    if !enabled && !externalActive() { fputs("refusing: no external display active\n", stderr); return false }
    var cfg: CGDisplayConfigRef?
    guard CGBeginDisplayConfiguration(&cfg) == .success, let cfg else { return false }
    let err = CGSConfigureDisplayEnabled(cfg, id, enabled)
    guard err == .success else { CGCancelDisplayConfiguration(cfg); fputs("CGSConfigureDisplayEnabled(\(id), \(enabled)) failed: \(err.rawValue)\n", stderr); return false }
    let done = CGCompleteDisplayConfiguration(cfg, .forSession)
    if done != .success { fputs("CGCompleteDisplayConfiguration failed: \(done.rawValue)\n", stderr) }
    return done == .success
}

func status() {
    for id in displays(true) {
        print("\(id)\t\(CGDisplayIsBuiltin(id) != 0 ? "built-in" : "external")\tactive=\(CGDisplayIsActive(id) != 0)\t\(CGDisplayPixelsWide(id))x\(CGDisplayPixelsHigh(id))")
    }
}

// watch: keep the built-in off whenever an external display is connected, back on when it's gone.
func log(_ msg: String) { print("\(Date()) \(msg)"); fflush(stdout) }

var lastState = ""

func reconcile() {
    // Log the raw display lists whenever they change, to diagnose odd states.
    let state = displays(true).map { id in
        "\(id)[vendor=\(String(CGDisplayVendorNumber(id), radix: 16)) model=\(String(CGDisplayModelNumber(id), radix: 16)) mm=\(Int(CGDisplayScreenSize(id).width)) active=\(CGDisplayIsActive(id)) real=\(isRealExternal(id))]"
    }.joined(separator: " ")
    if state != lastState { log(state); lastState = state }
    // An external counts only if it is physically online and not a mirror/phantom of nothing.
    let ext = externalActive()
    let bi = builtinActive()
    if ext && bi { log("external present -> built-in off: \(setBuiltin(false))") }
    else if !ext && !bi { log("no active display -> built-in on: \(setBuiltin(true))") }
}

switch CommandLine.arguments.dropFirst().first ?? "status" {
case "off": exit(setBuiltin(false) ? 0 : 1)
case "on": exit(setBuiltin(true) ? 0 : 1)
case "toggle": exit(setBuiltin(!builtinActive()) ? 0 : 1)
case "status": status()
case "watch":
    CGDisplayRegisterReconfigurationCallback({ _, flags, _ in
        guard !flags.contains(.beginConfigurationFlag) else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { reconcile() }
    }, nil)
    // Polling fallback: the reconfiguration callback isn't reliably delivered when the last
    // active display disappears, which would otherwise leave the built-in dark.
    Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { _ in reconcile() }
    log("watching")
    reconcile()
    RunLoop.main.run()
default: print("usage: idoff [status|off|on|toggle|watch]"); exit(2)
}
