#import <Foundation/Foundation.h>
@interface SAIBridge : NSObject
+ (void)log:(NSString *)fmt, ... NS_FORMAT_FUNCTION(1, 2);
// Called for every ACE object Siri builds; picks out the recognised speech.
+ (void)inspectAceObject:(id)obj dictionary:(NSDictionary *)dict;
// Called when Siri's UI asks for an assistant utterance's text; returns the AI reply or nil (= keep stock Siri's).
+ (NSString *)replacementForObject:(id)obj;
@end
