import Foundation

/// Runs main-actor code from a callback that macOS delivers on the main thread (timers, Network
/// handlers on the main queue) without asking the Swift runtime which executor is current.
///
/// `MainActor.assumeIsolated` asks it, and in November and December that question itself crashed
/// JARVIS (EXC_BAD_ACCESS at 0x1e in `swift_task_isMainExecutorImpl`, from 1-second and 30 Hz timers).
/// The cause, found on 15 December: an Objective-C exception (AVFAudio, with the Mac asleep) had crossed
/// a Swift task and AppKit had swallowed it, so the runtime's "current executor" pointed to a dead stack
/// frame. The exceptions are now caught where they are raised (`ObjCGuard`); this stays as a second
/// defence. The main thread is checked with `Thread.isMainThread`, which reads no runtime state; on any
/// other thread the code is queued on the main one instead of crashing.
func onMainThread(_ body: @escaping @MainActor () -> Void) {
    if Thread.isMainThread {
        // Same calling convention: the global-actor mark is not part of the closure's layout.
        unsafeBitCast(body, to: (() -> Void).self)()
    } else {
        DispatchQueue.main.async { unsafeBitCast(body, to: (() -> Void).self)() }
    }
}
