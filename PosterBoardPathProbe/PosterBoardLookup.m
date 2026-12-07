#import "PosterBoardLookup.h"
#import <dlfcn.h>
#import <objc/message.h>
#import <objc/runtime.h>

@implementation PosterBoardLookup

+ (NSDictionary<NSString *, id> *)runLS {
    NSString *bundleID = @"com.apple.PosterBoard";
    NSMutableArray<NSString *> *lines = [NSMutableArray array];
    [lines addObject:@"[PBProbe] Starting LSApplicationProxy-only test."];
    [lines addObject:[NSString stringWithFormat:@"[PBProbe] Target bundle ID: %@", bundleID]];

    // WCDuoGlass uses this framework load before resolving LSApplicationProxy.
    // Keep the handle loaded for the lifetime of this process.
    const char *frameworkPath = "/System/Library/Frameworks/CoreServices.framework/CoreServices";
    void *frameworkHandle = dlopen(frameworkPath, RTLD_NOW | RTLD_LOCAL);
    if (frameworkHandle) {
        [lines addObject:@"[PBProbe] CoreServices.framework loaded."];
    } else {
        const char *dlError = dlerror();
        [lines addObject:[NSString stringWithFormat:@"[PBProbe] CoreServices load did not succeed: %s", dlError ?: "unknown error"]];
        [lines addObject:@"[PBProbe] Continuing with runtime class lookup anyway."];
    }

    Class proxyClass = NSClassFromString(@"LSApplicationProxy");
    if (!proxyClass) {
        [lines addObject:@"[PBProbe] FAIL: LSApplicationProxy class is not present in this process."];
        return @{ @"success": @NO, @"path": [NSNull null], @"log": [lines componentsJoinedByString:@"\n"] };
    }
    [lines addObject:[NSString stringWithFormat:@"[PBProbe] Class found: %@", NSStringFromClass(proxyClass)]];

    SEL factorySelector = NSSelectorFromString(@"applicationProxyForIdentifier:");
    if (![proxyClass respondsToSelector:factorySelector]) {
        [lines addObject:@"[PBProbe] FAIL: applicationProxyForIdentifier: is not available."];
        return @{ @"success": @NO, @"path": [NSNull null], @"log": [lines componentsJoinedByString:@"\n"] };
    }
    [lines addObject:@"[PBProbe] Factory selector is available."];

    id proxy = nil;
    @try {
        proxy = ((id (*)(id, SEL, id))objc_msgSend)(proxyClass, factorySelector, bundleID);
    } @catch (NSException *exception) {
        [lines addObject:[NSString stringWithFormat:@"[PBProbe] FAIL: factory raised %@: %@", exception.name, exception.reason ?: @"no reason"]];
        return @{ @"success": @NO, @"path": [NSNull null], @"log": [lines componentsJoinedByString:@"\n"] };
    }

    if (!proxy) {
        [lines addObject:@"[PBProbe] FAIL: applicationProxyForIdentifier: returned nil."];
        return @{ @"success": @NO, @"path": [NSNull null], @"log": [lines componentsJoinedByString:@"\n"] };
    }
    [lines addObject:[NSString stringWithFormat:@"[PBProbe] Proxy created: %@", NSStringFromClass([proxy class])]];

    SEL dataContainerSelector = NSSelectorFromString(@"dataContainerURL");
    if (![proxy respondsToSelector:dataContainerSelector]) {
        [lines addObject:@"[PBProbe] FAIL: dataContainerURL is not implemented by this proxy."];
        return @{ @"success": @NO, @"path": [NSNull null], @"log": [lines componentsJoinedByString:@"\n"] };
    }
    [lines addObject:@"[PBProbe] dataContainerURL selector is available."];

    id urlValue = nil;
    @try {
        urlValue = ((id (*)(id, SEL))objc_msgSend)(proxy, dataContainerSelector);
    } @catch (NSException *exception) {
        [lines addObject:[NSString stringWithFormat:@"[PBProbe] FAIL: dataContainerURL raised %@: %@", exception.name, exception.reason ?: @"no reason"]];
        return @{ @"success": @NO, @"path": [NSNull null], @"log": [lines componentsJoinedByString:@"\n"] };
    }

    if (!urlValue || urlValue == [NSNull null]) {
        [lines addObject:@"[PBProbe] FAIL: dataContainerURL returned nil."];
        [lines addObject:@"[PBProbe] No fallback, container query, or filesystem inspection was attempted."];
        return @{ @"success": @NO, @"path": [NSNull null], @"log": [lines componentsJoinedByString:@"\n"] };
    }

    if (![urlValue isKindOfClass:[NSURL class]]) {
        [lines addObject:[NSString stringWithFormat:@"[PBProbe] FAIL: dataContainerURL returned %@ instead of NSURL.", NSStringFromClass([urlValue class])]];
        return @{ @"success": @NO, @"path": [NSNull null], @"log": [lines componentsJoinedByString:@"\n"] };
    }

    NSString *path = [(NSURL *)urlValue path];
    if (path.length == 0) {
        [lines addObject:@"[PBProbe] FAIL: URL has an empty path."];
        return @{ @"success": @NO, @"path": [NSNull null], @"log": [lines componentsJoinedByString:@"\n"] };
    }

    [lines addObject:@"[PBProbe] SUCCESS: dataContainerURL returned a path."];
    [lines addObject:[NSString stringWithFormat:@"[PBProbe] PATH: %@", path]];
    [lines addObject:@"[PBProbe] Finished. No files or directories were opened."];
    return @{ @"success": @YES, @"path": path, @"log": [lines componentsJoinedByString:@"\n"] };
}


+ (NSDictionary<NSString *, id> *)runMCM {
    NSString *bundleID = @"com.apple.PosterBoard";
    NSMutableArray<NSString *> *lines = [NSMutableArray array];
    [lines addObject:@"[PBProbe] Starting MCMAppDataContainer-only test."];
    [lines addObject:[NSString stringWithFormat:@"[PBProbe] Target bundle ID: %@", bundleID]];

    // Current projects commonly load this system library by its public dyld path.
    // Keep the legacy private-framework path as a load-only compatibility attempt.
    const char *libraryPaths[] = {
        "/usr/lib/libMobileContainerManager.dylib",
        "/System/Library/PrivateFrameworks/MobileContainerManager.framework/MobileContainerManager"
    };
    void *libraryHandle = NULL;
    for (NSUInteger i = 0; i < sizeof(libraryPaths) / sizeof(libraryPaths[0]); i++) {
        dlerror();
        libraryHandle = dlopen(libraryPaths[i], RTLD_NOW | RTLD_LOCAL);
        if (libraryHandle) {
            [lines addObject:[NSString stringWithFormat:@"[PBProbe] MobileContainerManager loaded: %s", libraryPaths[i]]];
            break;
        }
        const char *errorText = dlerror();
        [lines addObject:[NSString stringWithFormat:@"[PBProbe] dlopen failed (%s): %s", libraryPaths[i], errorText ?: "unknown error"]];
    }

    if (!libraryHandle) {
        [lines addObject:@"[PBProbe] FAIL: MobileContainerManager could not be loaded."];
        [lines addObject:@"[PBProbe] No other container API or filesystem method was attempted."];
        return @{ @"success": @NO, @"path": [NSNull null], @"log": [lines componentsJoinedByString:@"\n"] };
    }

    Class dataContainerClass = NSClassFromString(@"MCMAppDataContainer");
    if (!dataContainerClass) {
        [lines addObject:@"[PBProbe] FAIL: MCMAppDataContainer class is not present after loading the library."];
        return @{ @"success": @NO, @"path": [NSNull null], @"log": [lines componentsJoinedByString:@"\n"] };
    }
    [lines addObject:[NSString stringWithFormat:@"[PBProbe] Class found: %@", NSStringFromClass(dataContainerClass)]];

    SEL containerSelector = NSSelectorFromString(@"containerWithIdentifier:createIfNecessary:existed:error:");
    if (![dataContainerClass respondsToSelector:containerSelector]) {
        [lines addObject:@"[PBProbe] FAIL: containerWithIdentifier:createIfNecessary:existed:error: is unavailable."];
        return @{ @"success": @NO, @"path": [NSNull null], @"log": [lines componentsJoinedByString:@"\n"] };
    }
    [lines addObject:@"[PBProbe] MCM lookup selector is available."];
    [lines addObject:@"[PBProbe] createIfNecessary = NO (will not create a missing container)."];

    NSError *lookupError = nil;
    BOOL existed = NO;
    id container = nil;
    @try {
        typedef id (*MCMContainerLookup)(id, SEL, id, BOOL, BOOL *, NSError **);
        container = ((MCMContainerLookup)objc_msgSend)(dataContainerClass,
                                                       containerSelector,
                                                       bundleID,
                                                       NO,
                                                       &existed,
                                                       &lookupError);
    } @catch (NSException *exception) {
        [lines addObject:[NSString stringWithFormat:@"[PBProbe] FAIL: MCM lookup raised %@: %@", exception.name, exception.reason ?: @"no reason"]];
        return @{ @"success": @NO, @"path": [NSNull null], @"log": [lines componentsJoinedByString:@"\n"] };
    }

    [lines addObject:[NSString stringWithFormat:@"[PBProbe] Existing container flag: %@", existed ? @"YES" : @"NO"]];
    if (lookupError) {
        [lines addObject:[NSString stringWithFormat:@"[PBProbe] MCM error: %@ (domain=%@, code=%ld)", lookupError.localizedDescription ?: @"no description", lookupError.domain, (long)lookupError.code]];
    }

    if (!container) {
        [lines addObject:@"[PBProbe] FAIL: MCMAppDataContainer lookup returned nil."];
        [lines addObject:@"[PBProbe] No fallback, container enumeration, metadata read, or filesystem inspection was attempted."];
        return @{ @"success": @NO, @"path": [NSNull null], @"log": [lines componentsJoinedByString:@"\n"] };
    }
    [lines addObject:[NSString stringWithFormat:@"[PBProbe] Container object created: %@", NSStringFromClass([container class])]];

    SEL urlSelector = NSSelectorFromString(@"url");
    if (![container respondsToSelector:urlSelector]) {
        [lines addObject:@"[PBProbe] FAIL: returned container does not implement url."];
        return @{ @"success": @NO, @"path": [NSNull null], @"log": [lines componentsJoinedByString:@"\n"] };
    }

    id urlValue = nil;
    @try {
        urlValue = ((id (*)(id, SEL))objc_msgSend)(container, urlSelector);
    } @catch (NSException *exception) {
        [lines addObject:[NSString stringWithFormat:@"[PBProbe] FAIL: url raised %@: %@", exception.name, exception.reason ?: @"no reason"]];
        return @{ @"success": @NO, @"path": [NSNull null], @"log": [lines componentsJoinedByString:@"\n"] };
    }

    if (![urlValue isKindOfClass:[NSURL class]]) {
        [lines addObject:[NSString stringWithFormat:@"[PBProbe] FAIL: url returned %@.", urlValue ? NSStringFromClass([urlValue class]) : @"nil"]];
        return @{ @"success": @NO, @"path": [NSNull null], @"log": [lines componentsJoinedByString:@"\n"] };
    }

    NSString *path = [(NSURL *)urlValue path];
    if (path.length == 0) {
        [lines addObject:@"[PBProbe] FAIL: container URL has an empty path."];
        return @{ @"success": @NO, @"path": [NSNull null], @"log": [lines componentsJoinedByString:@"\n"] };
    }

    [lines addObject:@"[PBProbe] SUCCESS: MCMAppDataContainer returned a path."];
    [lines addObject:[NSString stringWithFormat:@"[PBProbe] PATH: %@", path]];
    [lines addObject:@"[PBProbe] Finished. No files or directories were opened."];
    return @{ @"success": @YES, @"path": path, @"log": [lines componentsJoinedByString:@"\n"] };
}

@end
