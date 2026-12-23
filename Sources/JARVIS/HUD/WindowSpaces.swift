import AppKit

extension NSWindow {
    /// Brings a panel that lives on every Space to the front, and makes sure macOS really shows it on this one.
    ///
    /// 27 November: after the Mac slept with the lid closed, the robot's speech bubble came back in no Space at
    /// all. AppKit counted it as visible (it was placed and typed every frame) but the window server drew it
    /// nowhere, so typed answers never appeared. The robot and the writing bar were fine: they set their
    /// collection behaviour again before showing. Setting it again here makes macOS tag the window for every
    /// Space once more. Returns false if it is still not on the active Space afterwards.
    @discardableResult
    func orderFrontOnEverySpace() -> Bool {
        let behavior = collectionBehavior
        collectionBehavior = []
        collectionBehavior = behavior
        orderFrontRegardless()
        return isOnActiveSpace
    }
}
