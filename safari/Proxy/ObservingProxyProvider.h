#import <NetworkExtension/NetworkExtension.h>

NS_ASSUME_NONNULL_BEGIN

@interface ObservingProxyProvider : NETransparentProxyProvider

- (void)startObservingWithCompletionHandler:
    (void (^NS_SWIFT_SENDABLE)(NSError *_Nullable error))completionHandler;

@end

NS_ASSUME_NONNULL_END
