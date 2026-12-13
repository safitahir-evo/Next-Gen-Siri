#import <Foundation/Foundation.h>
@interface SAIPrefs : NSObject
+ (id)get:(NSString *)key;
+ (BOOL)bool:(NSString *)key def:(BOOL)d;
+ (double)num:(NSString *)key def:(double)d;
+ (NSString *)str:(NSString *)key def:(NSString *)d;
+ (NSString *)keyForProvider:(NSString *)provider;
+ (NSString *)modelForProvider:(NSString *)provider;
+ (NSString *)systemPrompt;
@end
