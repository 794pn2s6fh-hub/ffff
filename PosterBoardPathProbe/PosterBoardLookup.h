#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

@interface PosterBoardLookup : NSObject
+ (NSDictionary<NSString *, id> *)runLS;
+ (NSDictionary<NSString *, id> *)runMCM;
@end

NS_ASSUME_NONNULL_END
