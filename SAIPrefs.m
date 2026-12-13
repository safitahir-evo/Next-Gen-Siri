#import "SAIPrefs.h"
#define SAI_DOMAIN CFSTR("com.siriai.prefs")

@implementation SAIPrefs
+ (id)get:(NSString *)key {
    CFPreferencesAppSynchronize(SAI_DOMAIN);
    return CFBridgingRelease(CFPreferencesCopyAppValue((__bridge CFStringRef)key, SAI_DOMAIN));
}
+ (BOOL)bool:(NSString *)key def:(BOOL)d { id v = [self get:key]; return v ? [v boolValue] : d; }
+ (double)num:(NSString *)key def:(double)d { id v = [self get:key]; return v ? [v doubleValue] : d; }
+ (NSString *)str:(NSString *)key def:(NSString *)d {
    id v = [self get:key];
    return ([v isKindOfClass:[NSString class]] && [v length]) ? v : d;
}
+ (NSString *)keyForProvider:(NSString *)p {
    NSString *k = [self str:[p stringByAppendingString:@"Key"] def:@""];
    return [k stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
}
+ (NSString *)modelForProvider:(NSString *)p {
    NSDictionary *defs = @{@"claude": @"claude-sonnet-5-5", @"openai": @"gpt-4o-mini", @"gemini": @"gemini-2.5-flash"};
    return [self str:[p stringByAppendingString:@"Model"] def:defs[p]];
}
+ (NSString *)systemPrompt {
    NSString *base = [self str:@"systemPrompt" def:
        @"You are Siri, Apple's voice assistant, speaking out loud. Reply in short, natural, conversational sentences. "
         "Never use markdown, lists, emojis or URLs. Keep answers to one to three sentences unless asked for more. "
         "You cannot control the phone (alarms, calls, settings); if asked, say so briefly."];
    NSString *name = [self str:@"userName" def:@""];
    if (name.length) base = [base stringByAppendingFormat:@" The user's name is %@.", name];
    return base;
}
@end
