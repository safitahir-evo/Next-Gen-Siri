#import "SAIBridge.h"
#import "SAIPrefs.h"
#import "SAIAIClient.h"

static NSCondition *sCond;
static NSString *sReply;
static BOOL sActive, sDone;
static NSInteger sTurn;
static NSDate *sStart;
static NSString *sLastText;
static NSDate *sLastTextTime;
static __weak id sClaimed;
static NSMutableArray *sHistory;

@implementation SAIBridge

+ (void)initialize { sCond = [NSCondition new]; sHistory = [NSMutableArray array]; }

+ (void)log:(NSString *)fmt, ... {
    va_list ap; va_start(ap, fmt);
    NSString *s = [[NSString alloc] initWithFormat:fmt arguments:ap];
    va_end(ap);
    NSLog(@"[SiriAI] %@", s);
    if (![SAIPrefs bool:@"debug" def:YES]) return;
    NSString *path = @"/var/mobile/Library/Logs/SiriAI.log";
    NSData *line = [[NSString stringWithFormat:@"%@ %@\n", [NSDate date], s] dataUsingEncoding:NSUTF8StringEncoding];
    NSFileHandle *h = [NSFileHandle fileHandleForWritingAtPath:path];
    if (!h) { [line writeToFile:path atomically:NO]; return; }
    [h seekToEndOfFile]; [h writeData:line]; [h closeFile];
}

#pragma mark - Transcript extraction

static id SAIFind(id o, NSString *key, int depth) {
    if (depth > 8) return nil;
    if ([o isKindOfClass:[NSDictionary class]]) {
        if (((NSDictionary *)o)[key]) return ((NSDictionary *)o)[key];
        for (id v in [(NSDictionary *)o allValues]) { id r = SAIFind(v, key, depth + 1); if (r) return r; }
    } else if ([o isKindOfClass:[NSArray class]]) {
        for (id v in o) { id r = SAIFind(v, key, depth + 1); if (r) return r; }
    }
    return nil;
}

static NSString *SAITranscript(NSDictionary *d) {
    NSArray *phrases = SAIFind(d, @"phrases", 0);
    NSMutableString *out = [NSMutableString string];
    BOOL lastNoSpaceAfter = NO;
    for (NSDictionary *ph in phrases) {
        NSArray *interp = ph[@"interpretations"];
        NSDictionary *first = interp.count ? interp[0] : nil;
        for (NSDictionary *tok in first[@"tokens"]) {
            NSString *t = tok[@"text"]; if (![t isKindOfClass:[NSString class]]) continue;
            if (out.length && ![tok[@"removeSpaceBefore"] boolValue] && !lastNoSpaceAfter) [out appendString:@" "];
            [out appendString:t];
            lastNoSpaceAfter = [tok[@"removeSpaceAfter"] boolValue];
        }
    }
    return out;
}

+ (void)inspectAceObject:(id)obj dictionary:(NSDictionary *)dict {
    NSString *cn = NSStringFromClass([obj class]);
    if (![cn hasPrefix:@"SA"]) return;
    if ([SAIPrefs bool:@"debug" def:YES]) [self log:@"ACE %@ keys=%@", cn, [dict isKindOfClass:[NSDictionary class]] ? [dict allKeys] : @"-"];
    if (![dict isKindOfClass:[NSDictionary class]]) return;
    if ([cn containsString:@"SpeechRecognized"]) {
        NSString *t = SAITranscript(dict);
        if (t.length) [self userSaid:t];
    }
}

#pragma mark - Ask the AI

static BOOL SAIIsDeviceCommand(NSString *t) {
    NSString *l = t.lowercaseString;
    for (NSString *k in @[@"timer", @"alarm", @"remind me", @"set a ", @"set my ", @"set the ", @"call ", @"text ", @"message ",
                          @"turn on", @"turn off", @"open ", @"flashlight", @"brightness", @"volume", @"wi-fi", @"wifi",
                          @"bluetooth", @"airplane", @"do not disturb", @"play ", @"pause", @"next song", @"screenshot",
                          @"navigate", @"directions to", @"add to my calendar", @"schedule a "]) {
        if ([l containsString:k]) return YES;
    }
    return NO;
}

+ (void)userSaid:(NSString *)text {
    text = [text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (text.length < 2 || ![SAIPrefs bool:@"enabled" def:YES]) return;

    [sCond lock];
    if ([text isEqualToString:sLastText] && [[NSDate date] timeIntervalSinceDate:sLastTextTime] < 5) { [sCond unlock]; return; }
    sLastText = text; sLastTextTime = [NSDate date];
    [sCond unlock];

    if ([SAIPrefs bool:@"passThroughCommands" def:YES] && SAIIsDeviceCommand(text)) {
        [sCond lock]; sActive = NO; sTurn++; [sCond unlock];
        [self log:@"Device command, leaving to stock Siri: %@", text];
        return;
    }

    [sCond lock];
    NSInteger turn = ++sTurn;
    sActive = YES; sDone = NO; sReply = nil; sClaimed = nil; sStart = [NSDate date];
    NSMutableArray *msgs = [sHistory mutableCopy];
    [msgs addObject:@{@"role": @"user", @"content": text}];
    [sCond unlock];

    [self log:@"Asking AI: %@", text];
    [SAIAIClient ask:msgs completion:^(NSString *reply, NSError *error) {
        [sCond lock];
        if (turn == sTurn) {
            if (error) { [SAIBridge log:@"AI error: %@", error.localizedDescription]; sActive = NO; }
            else {
                sReply = reply;
                [sHistory addObject:@{@"role": @"user", @"content": text}];
                [sHistory addObject:@{@"role": @"assistant", @"content": reply}];
                NSInteger keep = (NSInteger)[SAIPrefs num:@"historyTurns" def:6] * 2;
                while ((NSInteger)sHistory.count > keep) [sHistory removeObjectAtIndex:0];
                [SAIBridge log:@"AI replied (%lu chars)", (unsigned long)reply.length];
            }
            sDone = YES;
            [sCond broadcast];
        }
        [sCond unlock];
    }];
}

#pragma mark - Swap Siri's answer

+ (NSString *)replacementForObject:(id)obj {
    if ([NSStringFromClass([obj class]) containsString:@"User"]) return nil; // never touch the user's own bubble
    [sCond lock];
    if (!sActive || [[NSDate date] timeIntervalSinceDate:sStart] > 90) { [sCond unlock]; return nil; }
    if (sClaimed && sClaimed != obj) { [sCond unlock]; return nil; } // only the first utterance of a turn is replaced
    sClaimed = obj;
    NSDate *deadline = [NSDate dateWithTimeIntervalSinceNow:10];
    while (!sDone && [deadline timeIntervalSinceNow] > 0) [sCond waitUntilDate:deadline];
    NSString *r = sReply;
    [sCond unlock];
    return r;
}
@end
