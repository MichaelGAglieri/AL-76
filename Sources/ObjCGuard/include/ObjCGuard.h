#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// Runs `body` and returns the Objective-C exception it raised, if any.
///
/// Swift cannot catch these, and AVFAudio raises them for ordinary conditions (the output gone while the
/// lid is closed). One that crosses a Swift task is worse than a crash on the spot: AppKit swallows it,
/// the Swift runtime is left believing the task is still running, and the app dies later elsewhere.
/// Keep `body` to the call that can raise: what it was doing is abandoned midway.
NSException * _Nullable ObjCGuardCatch(void (NS_NOESCAPE ^body)(void));

NS_ASSUME_NONNULL_END
