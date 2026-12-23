import AVFoundation
import Foundation
import ObjCGuard
import Testing
@testable import JARVIS

/// The crashes with the lid closed (1.30.92): an exception from AVFAudio, raised while the Mac slept.
@Suite(.serialized) struct SleepTests {
    @Test func exceptionsAreCaughtNotPropagated() {
        let raised = ObjCGuardCatch { NSException(name: .genericException, reason: "prova", userInfo: nil).raise() }
        #expect(raised?.reason == "prova")
        #expect(ObjCGuardCatch {} == nil)
    }

    /// A player outside any engine: `play()` raises, as it does when the output has just gone.
    @Test func playingWithoutAnEngineDoesNotCrash() {
        let player = AVAudioPlayerNode()
        #expect(ObjCGuardCatch { player.play() } != nil)
    }

    /// The case that crashed the app a moment later: the exception inside a main-actor task.
    @Test func runtimeSurvivesAnExceptionInATask() async {
        await Task { @MainActor in
            _ = ObjCGuardCatch { NSException(name: .genericException, reason: nil, userInfo: nil).raise() }
        }.value
        await MainActor.run { MainActor.assumeIsolated {} }
    }

    @Test func wakeIsAnnouncedOnce() async {
        var wakes = 0
        let token = NotificationCenter.default.addObserver(forName: SystemWatch.woke, object: nil, queue: nil) { _ in wakes += 1 }
        defer { NotificationCenter.default.removeObserver(token) }
        SystemWatch.setAsleep(true)
        #expect(SystemWatch.asleep)
        SystemWatch.setAsleep(false)
        SystemWatch.setAsleep(false)   // "Mac sveglio" and "schermo acceso" both arrive
        #expect(!SystemWatch.asleep)
        await withCheckedContinuation { done in DispatchQueue.main.async { done.resume() } }
        #expect(wakes == 1)
    }
}
