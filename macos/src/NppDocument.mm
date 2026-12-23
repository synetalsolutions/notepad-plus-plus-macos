#import "NppDocument.h"
#import "NppEditor.h"
#import "NppConfig.h"
#import "ScintillaView.h"
#include "Scintilla.h"

@implementation NppDocument

- (instancetype)initUntitledWithIndex:(NSInteger)index {
    if ((self = [super init])) {
        _editor = [[NppEditor alloc] initWithFrame:NSMakeRect(0, 0, 800, 600)];
        _editor.document = self;
        [_editor setupScintilla];
        _untitledName = [NSString stringWithFormat:@"new %ld", (long)index];
        _isUntitled = YES;
        _encoding = @"UTF-8";
        _eolMode = SC_EOL_LF;
        _isModified = NO;
        _readOnly = NO;
        _language = [[NppConfig sharedConfig] normalLanguage];
        [_editor msg:SCI_SETEOLMODE wParam:_eolMode lParam:0];
        [_editor applyPreferences];
        [self applyDefaultLanguage];
    }
    return self;
}

- (void)applyDefaultLanguage {
    NppConfig *cfg = [NppConfig sharedConfig];
    NppLanguage *lang = [cfg languageNamed:cfg.defaultLanguageName] ?: [cfg normalLanguage];
    self.language = lang;
    [cfg applyLanguage:lang toView:self.editor.view];
    [self.editor applyPreferences];
}

- (NppLanguage *)detectLanguageFromContent:(NSString *)text {
    NppConfig *cfg = [NppConfig sharedConfig];
    if (text.length == 0) return nil;
    // Mirrors FileManager::detectLanguageFromTextBeginning in Buffer.cpp.
    NSInteger i = 0;
    if ([text characterAtIndex:0] == 0xFEFF) i = 1;
    NSCharacterSet *ws = [NSCharacterSet characterSetWithCharactersInString:@" \t\n\r"];
    while (i < (NSInteger)text.length) {
        if (![ws characterIsMember:[text characterAtIndex:i]]) break;
        i++;
    }
    if (i >= (NSInteger)text.length) return nil;
    NSUInteger maxLen = MIN((NSUInteger)40, (NSUInteger)(text.length - i));
    NSString *head = [text substringWithRange:NSMakeRange(i, maxLen)];
    NSRange nl = [head rangeOfCharacterFromSet:[NSCharacterSet newlineCharacterSet]];
    if (nl.location != NSNotFound) head = [head substringToIndex:nl.location];
    if ([head hasPrefix:@"#!"]) {
        NSDictionary *shebang = @{ @"sh": @"bash", @"python": @"python", @"perl": @"perl",
                                   @"php": @"php", @"ruby": @"ruby", @"node": @"javascript.js" };
        for (NSString *key in shebang) {
            if ([head rangeOfString:key].location != NSNotFound) return [cfg languageNamed:shebang[key]];
        }
        return nil;
    }
    if ([head hasPrefix:@"<?xml"]) return [cfg languageNamed:@"xml"];
    if ([head hasPrefix:@"<?php"]) return [cfg languageNamed:@"php"];
    if ([head hasPrefix:@"<html"] || [head hasPrefix:@"<!DOCTYPE html"]) return [cfg languageNamed:@"html"];
    if ([head hasPrefix:@"<?"]) return [cfg languageNamed:@"php"];
    return nil;
}

- (void)applyLanguageForFile {
    NppConfig *cfg = [NppConfig sharedConfig];
    NppLanguage *lang = self.filePath ? [cfg languageForFileName:self.filePath] : nil;
    if (!lang) lang = [cfg normalLanguage];
    // Notepad++ detects language from content when file name/extension gives plain text.
    if ([lang.name isEqualToString:@"normal"]) {
        NppLanguage *detected = [self detectLanguageFromContent:self.editor.text];
        if (detected) lang = detected;
    }
    self.language = lang;
    [cfg applyLanguage:lang toView:self.editor.view];
    [self.editor applyPreferences];
}

#pragma mark Loading

- (BOOL)loadFromFile:(NSString *)path error:(NSError **)error {
    NSError *readError = nil;
    NSData *data = [NSData dataWithContentsOfFile:path options:0 error:&readError];
    if (!data) {
        if (error) *error = readError;
        return NO;
    }
    NSString *text = nil;
    NSString *encoding = @"UTF-8";
    BOOL hasBOM = NO;
    [[NppConfig sharedConfig] decodeData:data intoString:&text detectedEncoding:&encoding hasBOM:&hasBOM];
    if (!text) text = @"";

    // Detect line ending style by counting CRLF, bare LF and bare CR.
    int eol = SC_EOL_LF;
    NSUInteger countCRLF = 0, countLF = 0, countCR = 0;
    NSUInteger n = text.length;
    for (NSUInteger i = 0; i < n; i++) {
        unichar c = [text characterAtIndex:i];
        if (c == '\r') {
            if (i + 1 < n && [text characterAtIndex:i + 1] == '\n') { countCRLF++; i++; }
            else countCR++;
        } else if (c == '\n') {
            countLF++;
        }
    }
    if (countCRLF >= countLF && countCRLF >= countCR && countCRLF > 0) eol = SC_EOL_CRLF;
    else if (countCR >= countLF && countCR > 0) eol = SC_EOL_CR;
    else eol = SC_EOL_LF;

    self.filePath = path;
    self.isUntitled = NO;
    self.encoding = encoding.length ? encoding : @"UTF-8";
    self.eolMode = eol;

    [self.editor msg:SCI_SETEOLMODE wParam:eol lParam:0];
    [self.editor msg:SCI_SETREADONLY wParam:0 lParam:0];
    [self.editor setText:text];
    [self.editor msg:SCI_SETSAVEPOINT wParam:0 lParam:0];
    [self.editor msg:SCI_EMPTYUNDOBUFFER wParam:0 lParam:0];
    self.isModified = NO;

    BOOL writable = [[NSFileManager defaultManager] isWritableFileAtPath:path];
    self.readOnly = !writable;
    [self.editor msg:SCI_SETREADONLY wParam:(self.readOnly ? 1 : 0) lParam:0];

    NSDictionary *attrs = [[NSFileManager defaultManager] attributesOfItemAtPath:path error:nil];
    self.fileModificationDate = attrs[NSFileModificationDate];

    [self applyLanguageForFile];
    [self.editor msg:SCI_COLOURISE wParam:0 lParam:-1];
    [self.editor msg:SCI_GOTOPOS wParam:0 lParam:0];
    self.isModified = NO;
    return YES;
}

#pragma mark Saving

- (NSString *)displayTitle {
    if (self.isUntitled || !self.filePath.length) return self.untitledName.length ? self.untitledName : @"new 1";
    return self.filePath.lastPathComponent;
}
- (NSString *)windowTitle {
    return self.filePath.length ? self.filePath : [self displayTitle];
}
- (NSString *)text {
    return [self.editor text];
}
- (void)setText:(NSString *)text {
    [self.editor setText:text];
}

- (NSData *)currentData {
    NSString *t = [self text] ?: @"";
    NppConfig *cfg = [NppConfig sharedConfig];
    return [cfg encodeString:t encodingName:self.encoding includeBOM:[cfg encodingHasBOM:self.encoding]];
}

- (BOOL)saveToFile:(NSString *)path error:(NSError **)error {
    NppConfig *cfg = [NppConfig sharedConfig];
    if (cfg.backupOnSave && [[NSFileManager defaultManager] fileExistsAtPath:path]) {
        NSString *backupDir = [NSSearchPathForDirectoriesInDomains(NSApplicationSupportDirectory, NSUserDomainMask, YES).firstObject
                               stringByAppendingPathComponent:@"Notepad++/backup"];
        [[NSFileManager defaultManager] createDirectoryAtPath:backupDir withIntermediateDirectories:YES attributes:nil error:nil];
        NSString *backup = [backupDir stringByAppendingPathComponent:[path.lastPathComponent stringByAppendingString:@".bak"]];
        [[NSFileManager defaultManager] removeItemAtPath:backup error:nil];
        [[NSFileManager defaultManager] copyItemAtPath:path toPath:backup error:nil];
    }
    NSData *data = [self currentData];
    NSError *writeError = nil;
    BOOL ok = [data writeToFile:path options:NSDataWritingAtomic error:&writeError];
    if (!ok) {
        if (error) *error = writeError;
        return NO;
    }
    BOOL wasUntitled = self.isUntitled;
    self.filePath = path;
    self.isUntitled = NO;
    [self.editor msg:SCI_SETSAVEPOINT wParam:0 lParam:0];
    self.isModified = NO;
    NSDictionary *attrs = [[NSFileManager defaultManager] attributesOfItemAtPath:path error:nil];
    self.fileModificationDate = attrs[NSFileModificationDate];
    if (wasUntitled) {
        [self applyLanguageForFile];
    }
    [[NppConfig sharedConfig] addRecentFile:path];
    return YES;
}

- (BOOL)save:(NSError **)error {
    if (!self.filePath.length || self.isUntitled) return NO;
    return [self saveToFile:self.filePath error:error];
}

- (BOOL)loadPath:(NSString *)path {
    return [self loadFromFile:path error:nil];
}

- (BOOL)savePath:(NSString *)path {
    return [self saveToFile:path error:nil];
}

#pragma mark Encoding / EOL

- (void)setEncoding:(NSString *)encoding markModified:(BOOL)modified {
    if (!encoding.length) return;
    BOOL changed = ![self.encoding isEqualToString:encoding];
    self.encoding = encoding;
    if (changed && modified) {
        // Mark document dirty so the new encoding gets written on save.
        [self.editor msg:SCI_SETSAVEPOINT wParam:0 lParam:0];
        // Force dirty by adding then removing a zero-length change isn't reliable; track state ourselves.
        self.isModified = YES;
    }
}

- (void)convertEOL:(int)eolMode {
    if (self.eolMode == eolMode) return;
    self.eolMode = eolMode;
    [self.editor msg:SCI_SETEOLMODE wParam:eolMode lParam:0];
    [self.editor msg:SCI_CONVERTEOLS wParam:eolMode lParam:0];
    self.isModified = YES;
}

@end
