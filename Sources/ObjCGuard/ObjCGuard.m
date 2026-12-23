#import "ObjCGuard.h"

NSException * _Nullable ObjCGuardCatch(void (NS_NOESCAPE ^body)(void)) {
    @try {
        body();
        return nil;
    } @catch (NSException *exception) {
        return exception;
    }
}
