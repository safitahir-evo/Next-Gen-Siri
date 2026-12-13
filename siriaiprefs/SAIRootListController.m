#import <Preferences/PSListController.h>
#import <Preferences/PSSpecifier.h>

@interface SAIRootListController : PSListController
@end

@implementation SAIRootListController
- (NSArray *)specifiers {
    if (!_specifiers) _specifiers = [self loadSpecifiersFromPlistName:@"Root" target:self];
    return _specifiers;
}
- (id)readPreferenceValue:(PSSpecifier *)spec {
    CFPropertyListRef v = CFPreferencesCopyAppValue((__bridge CFStringRef)[spec propertyForKey:@"key"], CFSTR("com.siriai.prefs"));
    return v ? CFBridgingRelease(v) : [spec propertyForKey:@"default"];
}
- (void)setPreferenceValue:(id)value specifier:(PSSpecifier *)spec {
    CFPreferencesSetAppValue((__bridge CFStringRef)[spec propertyForKey:@"key"], (__bridge CFPropertyListRef)value, CFSTR("com.siriai.prefs"));
    CFPreferencesAppSynchronize(CFSTR("com.siriai.prefs"));
}
@end
