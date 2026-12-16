#import "ObservingProxyProvider.h"

@implementation ObservingProxyProvider

- (void)startProxyWithOptions:(NSDictionary<NSString *, id> *)options
            completionHandler:(void (^)(NSError *_Nullable error))completionHandler {
  [self startObservingWithCompletionHandler:completionHandler];
}

- (void)startObservingWithCompletionHandler:
    (void (^NS_SWIFT_SENDABLE)(NSError *_Nullable error))completionHandler {
  completionHandler(nil);
}

@end
