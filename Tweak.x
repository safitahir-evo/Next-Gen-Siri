#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#import "SAIBridge.h"
#import "SAIPrefs.h"

// Siri's server talks to the Siri UI in "ACE" objects. The UI process (SiriViewService) builds them,
// shows their text in the Siri bubble and speaks `speakableText` in Siri's own voice.
// We watch the recognised speech, ask the AI, then swap the text of Siri's first reply.

@interface AceObject : NSObject
- (id)initWithDictionary:(NSDictionary *)dict context:(id)ctx;
@end

@interface SAUIAssistantUtteranceView : NSObject
- (NSString *)text;
- (NSString *)speakableText;
@end

%group AceHooks
%hook AceObject
- (id)initWithDictionary:(NSDictionary *)dict context:(id)ctx {
    id r = %orig;
    @try { [SAIBridge inspectAceObject:r dictionary:dict]; } @catch (NSException *e) {}
    return r;
}
%end
%end

%group UtteranceHooks
%hook SAUIAssistantUtteranceView
- (NSString *)text {
    NSString *o = %orig;
    NSString *r = [SAIBridge replacementForObject:self];
    return r ?: o;
}
- (NSString *)speakableText {
    NSString *o = %orig;
    NSString *r = [SAIBridge replacementForObject:self];
    return r ?: o;
}
%end
%end

// Siri's frameworks can load lazily, so keep checking for a few seconds.
static void SAIAttach(int attempt) {
    static BOOL ace = NO, utt = NO;
    if (!ace && objc_getClass("AceObject")) { %init(AceHooks); ace = YES; [SAIBridge log:@"hooked AceObject"]; }
    if (!utt && objc_getClass("SAUIAssistantUtteranceView")) { %init(UtteranceHooks); utt = YES; [SAIBridge log:@"hooked SAUIAssistantUtteranceView"]; }
    if (ace && utt) return;
    if (attempt < 40) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ SAIAttach(attempt + 1); });
    } else {
        [SAIBridge log:@"GAVE UP: AceObject=%d SAUIAssistantUtteranceView=%d (class names differ on this iOS)", ace, utt];
    }
}

%ctor {
    [SAIBridge log:@"SiriAI loaded in %@", [[NSProcessInfo processInfo] processName]];
    SAIAttach(0);
}
