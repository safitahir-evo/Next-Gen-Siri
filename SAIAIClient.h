#import <Foundation/Foundation.h>
@interface SAIAIClient : NSObject
// messages: [{role: "user"|"assistant", content: "..."}], last one is the new user message
+ (void)ask:(NSArray<NSDictionary *> *)messages completion:(void (^)(NSString *reply, NSError *error))done;
@end
