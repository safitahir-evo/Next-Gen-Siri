#import "SAIAIClient.h"
#import "SAIPrefs.h"

@implementation SAIAIClient

+ (NSError *)err:(NSString *)m { return [NSError errorWithDomain:@"SiriAI" code:1 userInfo:@{NSLocalizedDescriptionKey: m}]; }

+ (void)ask:(NSArray *)messages completion:(void (^)(NSString *, NSError *))done {
    NSString *primary = [SAIPrefs str:@"provider" def:@"claude"];
    NSMutableArray *order = [NSMutableArray arrayWithObject:primary];
    if ([SAIPrefs bool:@"autoFallback" def:YES]) {
        for (NSString *p in @[@"claude", @"openai", @"gemini"]) if (![p isEqualToString:primary]) [order addObject:p];
    }
    [self try:order index:0 messages:messages lastError:nil completion:done];
}

+ (void)try:(NSArray *)order index:(NSUInteger)i messages:(NSArray *)msgs lastError:(NSError *)last completion:(void (^)(NSString *, NSError *))done {
    if (i >= order.count) {
        done(nil, last ?: [self err:@"No API key set. Add one in Settings > SiriAI."]);
        return;
    }
    NSString *p = order[i];
    NSString *key = [SAIPrefs keyForProvider:p];
    if (!key.length) { [self try:order index:i + 1 messages:msgs lastError:last completion:done]; return; }

    NSURLRequest *req = [self requestFor:p key:key messages:msgs];
    [[[NSURLSession sharedSession] dataTaskWithRequest:req completionHandler:^(NSData *data, NSURLResponse *resp, NSError *error) {
        NSInteger code = [(NSHTTPURLResponse *)resp statusCode];
        id json = data ? [NSJSONSerialization JSONObjectWithData:data options:0 error:nil] : nil;
        if (error || code < 200 || code >= 300) {
            NSString *m = error.localizedDescription;
            id e = [json isKindOfClass:[NSDictionary class]] ? json[@"error"] : nil;
            if ([e isKindOfClass:[NSDictionary class]] && e[@"message"]) m = e[@"message"];
            [self try:order index:i + 1 messages:msgs
                lastError:[self err:[NSString stringWithFormat:@"%@ error: %@", p, m ?: [NSString stringWithFormat:@"HTTP %ld", (long)code]]]
                completion:done];
            return;
        }
        NSString *text = [self parse:p json:json];
        if (!text.length) {
            [self try:order index:i + 1 messages:msgs lastError:[self err:[p stringByAppendingString:@" returned an empty reply."]] completion:done];
            return;
        }
        done([text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]], nil);
    }] resume];
}

+ (NSURLRequest *)requestFor:(NSString *)p key:(NSString *)key messages:(NSArray *)msgs {
    NSString *model = [SAIPrefs modelForProvider:p];
    NSString *sys = [SAIPrefs systemPrompt];
    int maxTok = (int)[SAIPrefs num:@"maxTokens" def:300];
    double temp = [SAIPrefs num:@"temperature" def:0.7];
    NSMutableURLRequest *r;
    NSDictionary *body;

    if ([p isEqualToString:@"claude"]) {
        r = [NSMutableURLRequest requestWithURL:[NSURL URLWithString:@"https://api.anthropic.com/v1/messages"]];
        [r setValue:key forHTTPHeaderField:@"x-api-key"];
        [r setValue:@"2023-06-01" forHTTPHeaderField:@"anthropic-version"];
        body = @{@"model": model, @"max_tokens": @(maxTok), @"system": sys, @"messages": msgs, @"temperature": @(MIN(1.0, temp))};
    } else if ([p isEqualToString:@"openai"]) {
        r = [NSMutableURLRequest requestWithURL:[NSURL URLWithString:@"https://api.openai.com/v1/chat/completions"]];
        [r setValue:[@"Bearer " stringByAppendingString:key] forHTTPHeaderField:@"Authorization"];
        NSMutableArray *m = [NSMutableArray arrayWithObject:@{@"role": @"system", @"content": sys}];
        [m addObjectsFromArray:msgs];
        NSMutableDictionary *b = [@{@"model": model, @"messages": m, @"max_completion_tokens": @(maxTok)} mutableCopy];
        BOOL reasoning = [model hasPrefix:@"gpt-5"] || [model hasPrefix:@"o1"] || [model hasPrefix:@"o3"] || [model hasPrefix:@"o4"];
        if (!reasoning) b[@"temperature"] = @(temp);
        body = b;
    } else {
        NSString *url = [NSString stringWithFormat:@"https://generativelanguage.googleapis.com/v1beta/models/%@:generateContent", model];
        r = [NSMutableURLRequest requestWithURL:[NSURL URLWithString:url]];
        [r setValue:key forHTTPHeaderField:@"x-goog-api-key"];
        NSMutableArray *contents = [NSMutableArray array];
        for (NSDictionary *m in msgs) {
            [contents addObject:@{@"role": [m[@"role"] isEqualToString:@"assistant"] ? @"model" : @"user",
                                  @"parts": @[@{@"text": m[@"content"]}]}];
        }
        body = @{@"systemInstruction": @{@"parts": @[@{@"text": sys}]},
                 @"contents": contents,
                 @"generationConfig": @{@"maxOutputTokens": @(maxTok), @"temperature": @(temp)}};
    }
    r.HTTPMethod = @"POST";
    r.timeoutInterval = 30;
    [r setValue:@"application/json" forHTTPHeaderField:@"Content-Type"];
    r.HTTPBody = [NSJSONSerialization dataWithJSONObject:body options:0 error:nil];
    return r;
}

+ (NSString *)parse:(NSString *)p json:(id)j {
    if (![j isKindOfClass:[NSDictionary class]]) return nil;
    NSMutableString *out = [NSMutableString string];
    if ([p isEqualToString:@"claude"]) {
        for (NSDictionary *b in j[@"content"]) if ([b[@"type"] isEqualToString:@"text"]) [out appendString:b[@"text"] ?: @""];
    } else if ([p isEqualToString:@"openai"]) {
        NSArray *c = j[@"choices"];
        if (c.count) [out appendString:c[0][@"message"][@"content"] ?: @""];
    } else {
        NSArray *c = j[@"candidates"];
        if (c.count) for (NSDictionary *part in c[0][@"content"][@"parts"]) [out appendString:part[@"text"] ?: @""];
    }
    return out;
}
@end
