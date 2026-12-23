#import "NppEditor.h"
#import "NppConfig.h"
#import "NppDocument.h"
#import "ScintillaView.h"

#include <string>
#include <vector>
#include <algorithm>

static const int kBookmarkMarker = 20;
static const int kSmartHighlightIndicator = 29;

static int scColour(int rgb) {
    return [NppStyle scintillaColourFromRGB:rgb];
}

@interface NppEditor () <ScintillaNotificationProtocol>
@end

@implementation NppEditor {
    NSInteger _cachedDigits;
    NSInteger _cachedMargin0Width;
    BOOL _inSmartHighlight;
    BOOL _recordingMacro;
    NSMutableArray<NSDictionary *> *_macroActions;
}

- (instancetype)initWithFrame:(NSRect)frame {
    if ((self = [super init])) {
        _view = [[ScintillaView alloc] initWithFrame:frame];
        _view.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
        _view.delegate = self;
    }
    return self;
}

- (void)dealloc {
    _view.delegate = nil;
}

- (long)msg:(unsigned int)message wParam:(unsigned long)wParam lParam:(long)lParam {
    return (long)[_view message:message wParam:wParam lParam:lParam];
}

- (NSView *)nsView {
    return _view;
}

#pragma mark Text helpers

- (NSString *)textInRange:(NSInteger)start length:(NSInteger)length {
    if (length <= 0) return @"";
    std::vector<char> buffer((size_t)length + 1, 0);
    Sci_TextRangeFull tr;
    tr.chrg.cpMin = start;
    tr.chrg.cpMax = start + length;
    tr.lpstrText = buffer.data();
    [self msg:SCI_GETTEXTRANGEFULL wParam:0 lParam:(sptr_t)&tr];
    buffer[(size_t)length] = '\0';
    NSString *s = [NSString stringWithUTF8String:buffer.data()];
    return s ?: @"";
}

- (NSString *)text {
    NSInteger len = [self textLength];
    if (len <= 0) return @"";
    std::vector<char> buffer((size_t)len + 1, 0);
    [self msg:SCI_GETTEXT wParam:len + 1 lParam:(sptr_t)buffer.data()];
    buffer[(size_t)len] = '\0';
    NSString *s = [NSString stringWithUTF8String:buffer.data()];
    return s ?: @"";
}

- (void)setText:(NSString *)text {
    NSData *data = [(text ?: @"") dataUsingEncoding:NSUTF8StringEncoding];
    std::string s((const char *)data.bytes, data.length);
    [self msg:SCI_SETTEXT wParam:0 lParam:(sptr_t)s.c_str()];
}

- (NSInteger)textLength {
    return (NSInteger)[self msg:SCI_GETLENGTH wParam:0 lParam:0];
}
- (NSInteger)caretPosition {
    return (NSInteger)[self msg:SCI_GETCURRENTPOS wParam:0 lParam:0];
}
- (NSInteger)selectionLength {
    NSInteger s = (NSInteger)[self msg:SCI_GETSELECTIONSTART wParam:0 lParam:0];
    NSInteger e = (NSInteger)[self msg:SCI_GETSELECTIONEND wParam:0 lParam:0];
    return e >= s ? e - s : s - e;
}
- (NSInteger)lineCount {
    return (NSInteger)[self msg:SCI_GETLINECOUNT wParam:0 lParam:0];
}
- (NSInteger)currentLine {
    NSInteger pos = [self caretPosition];
    return (NSInteger)[self msg:SCI_LINEFROMPOSITION wParam:(uptr_t)pos lParam:0] + 1;
}
- (NSInteger)currentColumn {
    NSInteger pos = [self caretPosition];
    return (NSInteger)[self msg:SCI_GETCOLUMN wParam:(uptr_t)pos lParam:0] + 1;
}
- (NSInteger)zoom {
    return (NSInteger)[self msg:SCI_GETZOOM wParam:0 lParam:0];
}
- (void)setZoom:(NSInteger)zoom {
    zoom = MAX(-10, MIN(20, zoom));
    [self msg:SCI_SETZOOM wParam:(uptr_t)zoom lParam:0];
}

#pragma mark Setup

- (void)setupScintilla {
    NppConfig *cfg = [NppConfig sharedConfig];
    [self msg:SCI_SETCODEPAGE wParam:SC_CP_UTF8 lParam:0];
    [self msg:SCI_SETEOLMODE wParam:SC_EOL_LF lParam:0];
    [self msg:SCI_SETTABWIDTH wParam:(uptr_t)cfg.tabSize lParam:0];
    [self msg:SCI_SETUSETABS wParam:cfg.useSpacesInsteadOfTabs ? 0 : 1 lParam:0];
    [self msg:SCI_SETBACKSPACEUNINDENTS wParam:1 lParam:0];
    [self msg:SCI_SETTABINDENTS wParam:1 lParam:0];
    [self msg:SCI_SETSCROLLWIDTHTRACKING wParam:1 lParam:0];
    [self msg:SCI_SETMULTIPLESELECTION wParam:1 lParam:0];
    [self msg:SCI_SETADDITIONALSELECTIONTYPING wParam:1 lParam:0];
    [self msg:SCI_SETRECTANGULARSELECTIONMODIFIER wParam:SCMOD_ALT lParam:0];
    [self msg:SCI_SETAUTOMATICFOLD wParam:(SC_AUTOMATICFOLD_SHOW | SC_AUTOMATICFOLD_CHANGE) lParam:0];
    [self msg:SCI_SETWRAPINDENTMODE wParam:SC_WRAPINDENT_SAME lParam:0];

    // Autocomplete defaults.
    [self msg:SCI_AUTOCSETSEPARATOR wParam:' ' lParam:0];
    [self msg:SCI_AUTOCSETIGNORECASE wParam:1 lParam:0];
    [self msg:SCI_AUTOCSETORDER wParam:SC_ORDER_PRESORTED lParam:0];
    [self msg:SCI_AUTOCSETCASEINSENSITIVEBEHAVIOUR wParam:SC_CASEINSENSITIVEBEHAVIOUR_IGNORECASE lParam:0];

    // Margins follow Notepad++ layout:
    // 0 line numbers, 1 bookmark symbol margin (16px), 2 change history (9px), 3 fold margin (14px).
    [self msg:SCI_SETMARGINTYPEN wParam:0 lParam:SC_MARGIN_NUMBER];
    [self msg:SCI_SETMARGINWIDTHN wParam:0 lParam:44];
    [self msg:SCI_SETMARGINTYPEN wParam:1 lParam:SC_MARGIN_COLOUR];
    [self msg:SCI_SETMARGINWIDTHN wParam:1 lParam:16];
    [self msg:SCI_SETMARGINTYPEN wParam:2 lParam:SC_MARGIN_COLOUR];
    [self msg:SCI_SETMARGINWIDTHN wParam:2 lParam:9];
    [self msg:SCI_SETMARGINTYPEN wParam:3 lParam:SC_MARGIN_SYMBOL];
    [self msg:SCI_SETMARGINWIDTHN wParam:3 lParam:14];
    [self msg:SCI_SETMARGINSENSITIVEN wParam:1 lParam:1];
    [self msg:SCI_SETMARGINSENSITIVEN wParam:3 lParam:1];
    [self msg:SCI_SETMARGINMASKN wParam:1 lParam:(1 << kBookmarkMarker)];
    [self msg:SCI_SETMARGINMASKN wParam:3 lParam:SC_MASK_FOLDERS];

    // Bookmark marker.
    [self msg:SCI_MARKERDEFINE wParam:kBookmarkMarker lParam:SC_MARK_BOOKMARK];
    [self msg:SCI_MARKERSETFORE wParam:kBookmarkMarker lParam:scColour(0xFFFFFF)];
    [self msg:SCI_MARKERSETBACK wParam:kBookmarkMarker lParam:scColour(0x1E6FD9)];
    [self msg:SCI_MARKERSETALPHA wParam:kBookmarkMarker lParam:255];

    // Smart highlighting indicator defaults.
    [self msg:SCI_INDICSETSTYLE wParam:kSmartHighlightIndicator lParam:INDIC_ROUNDBOX];
    [self msg:SCI_INDICSETALPHA wParam:kSmartHighlightIndicator lParam:90];
    [self msg:SCI_INDICSETUNDER wParam:kSmartHighlightIndicator lParam:1];

    _cachedDigits = 0;
    _cachedMargin0Width = 0;
    [self applyPreferences];
}

- (void)applyGlobalStyles {
    [[NppConfig sharedConfig] applyGlobalStylesToView:self.view];
    [self msg:SCI_SETAUTOMATICFOLD wParam:(SC_AUTOMATICFOLD_SHOW | SC_AUTOMATICFOLD_CHANGE) lParam:0];
}

- (void)applyPreferences {
    NppConfig *cfg = [NppConfig sharedConfig];
    [self msg:SCI_SETWRAPMODE wParam:(cfg.wordWrap ? SC_WRAP_WORD : SC_WRAP_NONE) lParam:0];
    [self msg:SCI_SETVIEWWS wParam:(cfg.showWhitespace ? SCWS_VISIBLEALWAYS : SCWS_INVISIBLE) lParam:0];
    [self msg:SCI_SETVIEWEOL wParam:(cfg.showEOL ? 1 : 0) lParam:0];
    [self msg:SCI_SETTABWIDTH wParam:(uptr_t)cfg.tabSize lParam:0];
    [self msg:SCI_SETUSETABS wParam:cfg.useSpacesInsteadOfTabs ? 0 : 1 lParam:0];
    [self msg:SCI_SETMARGINWIDTHN wParam:1 lParam:cfg.showSymbolMargin ? 16 : 0];
    [self msg:SCI_SETMARGINWIDTHN wParam:2 lParam:cfg.showSymbolMargin ? 9 : 0];
    [self msg:SCI_SETMARGINWIDTHN wParam:3 lParam:cfg.showSymbolMargin ? 14 : 0];
    BOOL indentGuides = [[NSUserDefaults standardUserDefaults] boolForKey:@"ShowIndentGuides"];
    [self msg:SCI_SETINDENTATIONGUIDES wParam:(indentGuides ? SC_IV_LOOKBOTH : SC_IV_NONE) lParam:0];
    [self msg:SCI_SETINDENT wParam:(uptr_t)cfg.tabSize lParam:0];
    if (!cfg.showLineNumbers) {
        [self msg:SCI_SETMARGINWIDTHN wParam:0 lParam:0];
        _cachedMargin0Width = 0;
    } else {
        _cachedDigits = 0;
        [self updateLineNumberWidth];
    }
    [self applyGlobalStyles];
}

- (void)redoLanguageStyling {
    if (!self.document) return;
    [[NppConfig sharedConfig] applyLanguage:self.document.language toView:self.view];
    [self applyPreferences];
    [self msg:SCI_COLOURISE wParam:0 lParam:-1];
}

- (void)updateLineNumberWidth {
    NppConfig *cfg = [NppConfig sharedConfig];
    if (!cfg.showLineNumbers) return;
    NSInteger lines = [self lineCount];
    if (lines < 1) lines = 1;
    NSInteger digits = 1;
    while (lines >= 10) { lines /= 10; digits++; }
    if (digits < 3) digits = 3;
    NSString *sample = [@"" stringByPaddingToLength:digits withString:@"9" startingAtIndex:0];
    NSInteger textWidth = (NSInteger)[self msg:SCI_TEXTWIDTH wParam:STYLE_LINENUMBER lParam:(sptr_t)[sample UTF8String]];
    NSInteger width = textWidth + 12;
    if (width < 36) width = 36;
    if (width != _cachedMargin0Width || digits != _cachedDigits) {
        _cachedDigits = digits;
        _cachedMargin0Width = width;
        [self msg:SCI_SETMARGINWIDTHN wParam:0 lParam:(uptr_t)width];
    }
}

- (void)updateSmartHighlight {
    if (_inSmartHighlight) return;
    NppConfig *cfg = [NppConfig sharedConfig];
    _inSmartHighlight = YES;
    NSInteger docLen = [self textLength];
    [self msg:SCI_SETINDICATORCURRENT wParam:kSmartHighlightIndicator lParam:0];
    [self msg:SCI_INDICATORCLEARRANGE wParam:0 lParam:(sptr_t)docLen];
    if (cfg.smartHighlighting) {
        NSInteger start = (NSInteger)[self msg:SCI_GETSELECTIONSTART wParam:0 lParam:0];
        NSInteger end = (NSInteger)[self msg:SCI_GETSELECTIONEND wParam:0 lParam:0];
        if (start > end) { NSInteger t = start; start = end; end = t; }
        NSInteger len = end - start;
        if (len > 0 && len <= 128) {
            NSString *sel = [self textInRange:start length:len];
            if (sel.length && ![sel containsString:@"\n"] && ![sel containsString:@"\r"] &&
                [sel rangeOfCharacterFromSet:[NSCharacterSet alphanumericCharacterSet]].location != NSNotFound) {
                NSData *needleData = [sel dataUsingEncoding:NSUTF8StringEncoding];
                if (needleData.length) {
                    [self msg:SCI_SETSEARCHFLAGS wParam:(SCFIND_MATCHCASE | SCFIND_WHOLEWORD) lParam:0];
                    NSInteger pos = 0;
                    int count = 0;
                    while (pos < docLen && count < 4000) {
                        [self msg:SCI_SETTARGETSTART wParam:(uptr_t)pos lParam:0];
                        [self msg:SCI_SETTARGETEND wParam:(uptr_t)docLen lParam:0];
                        sptr_t found = [self msg:SCI_SEARCHINTARGET wParam:(uptr_t)needleData.length lParam:(sptr_t)needleData.bytes];
                        if (found < 0) break;
                        sptr_t targetEnd = [self msg:SCI_GETTARGETEND wParam:0 lParam:0];
                        if (targetEnd <= pos) break;
                        [self msg:SCI_INDICATORFILLRANGE wParam:(uptr_t)found lParam:targetEnd - found];
                        pos = targetEnd;
                        count++;
                    }
                    [self msg:SCI_SETSEARCHFLAGS wParam:0 lParam:0];
                }
            }
        }
    }
    _inSmartHighlight = NO;
}

#pragma mark Navigation / bookmarks

- (void)scrollToCaret {
    [self msg:SCI_SCROLLCARET wParam:0 lParam:0];
}

- (void)goToLine:(NSInteger)lineOneBased column:(NSInteger)columnOneBased {
    NSInteger lines = [self lineCount];
    NSInteger line = MAX(1, MIN(lineOneBased, lines));
    NSInteger pos = (NSInteger)[self msg:SCI_POSITIONFROMLINE wParam:(uptr_t)(line - 1) lParam:0];
    if (columnOneBased > 1) {
        pos = (NSInteger)[self msg:SCI_FINDCOLUMN wParam:(uptr_t)(line - 1) lParam:(sptr_t)(columnOneBased - 1)];
    }
    [self msg:SCI_GOTOPOS wParam:(uptr_t)pos lParam:0];
    [self msg:SCI_ENSUREVISIBLEENFORCEPOLICY wParam:(uptr_t)(line - 1) lParam:0];
    [self scrollToCaret];
}

- (void)toggleBookmark {
    NSInteger pos = [self caretPosition];
    NSInteger line = (NSInteger)[self msg:SCI_LINEFROMPOSITION wParam:(uptr_t)pos lParam:0];
    int markers = (int)[self msg:SCI_MARKERGET wParam:(uptr_t)line lParam:0];
    if (markers & (1 << kBookmarkMarker)) {
        [self msg:SCI_MARKERDELETE wParam:(uptr_t)line lParam:kBookmarkMarker];
    } else {
        [self msg:SCI_MARKERADD wParam:(uptr_t)line lParam:kBookmarkMarker];
    }
}

- (void)bookmarkNext:(BOOL)forward {
    NSInteger pos = [self caretPosition];
    NSInteger line = (NSInteger)[self msg:SCI_LINEFROMPOSITION wParam:(uptr_t)pos lParam:0];
    NSInteger lines = [self lineCount];
    NSInteger found = -1;
    if (forward) {
        found = (NSInteger)[self msg:SCI_MARKERNEXT wParam:(uptr_t)(line + 1) lParam:(1 << kBookmarkMarker)];
        if (found < 0) found = (NSInteger)[self msg:SCI_MARKERNEXT wParam:0 lParam:(1 << kBookmarkMarker)];
    } else {
        found = (NSInteger)[self msg:SCI_MARKERPREVIOUS wParam:(uptr_t)(line - 1) lParam:(1 << kBookmarkMarker)];
        if (found < 0) found = (NSInteger)[self msg:SCI_MARKERPREVIOUS wParam:(uptr_t)(lines - 1) lParam:(1 << kBookmarkMarker)];
    }
    if (found >= 0) {
        [self msg:SCI_ENSUREVISIBLE wParam:(uptr_t)found lParam:0];
        [self msg:SCI_GOTOLINE wParam:(uptr_t)found lParam:0];
        [self scrollToCaret];
    }
}

- (void)clearAllBookmarks {
    [self msg:SCI_MARKERDELETEALL wParam:kBookmarkMarker lParam:0];
}

- (void)grabFocus {
    NSWindow *window = self.view.window;
    if (!window) return;
    SCIContentView *content = [self.view content];
    if (content) [window makeFirstResponder:content];
}

#pragma mark Autocomplete

- (void)showAutocompleteForChar:(int)ch {
    NppConfig *cfg = [NppConfig sharedConfig];
    if (!cfg.autoCompleteEnabled || !self.document) return;
    BOOL isWordChar = (ch == '_' || (ch >= 'a' && ch <= 'z') || (ch >= 'A' && ch <= 'Z') || (ch >= '0' && ch <= '9'));
    if (!isWordChar) return;
    [self presentAutocompleteAllowShort:NO];
}

- (void)triggerAutocomplete {
    if (!self.document) return;
    if ([self msg:SCI_AUTOCACTIVE wParam:0 lParam:0]) return;
    [self presentAutocompleteAllowShort:YES];
}

- (void)presentAutocompleteAllowShort:(BOOL)allowShort {
    if (!self.document) return;
    NppConfig *cfg = [NppConfig sharedConfig];
    NppLanguage *lang = self.document.language;
    if (!lang || [lang.lexerName isEqualToString:@"null"]) return;
    if ([self msg:SCI_AUTOCACTIVE wParam:0 lParam:0]) return;
    NSInteger pos = [self msg:SCI_GETCURRENTPOS wParam:0 lParam:0];
    NSInteger start = (NSInteger)[self msg:SCI_WORDSTARTPOSITION wParam:(uptr_t)pos lParam:1];
    NSInteger prefixLen = pos - start;
    if (prefixLen < 0 || prefixLen > 64) return;
    if (!allowShort && prefixLen < 2) return;
    NSString *prefix = prefixLen > 0 ? [self textInRange:start length:prefixLen] : @"";
    if (prefixLen > 0 && !prefix.length) return;
    if (prefix.length && [prefix rangeOfCharacterFromSet:[NSCharacterSet letterCharacterSet]].location == NSNotFound) return;

    NSString *lowerPrefix = prefix.lowercaseString;
    NSMutableSet<NSString *> *set = [NSMutableSet set];
    NSMutableArray<NSString *> *ordered = [NSMutableArray array];

    // API file entries.
    NSArray<NppApiEntry *> *api = [cfg apiEntriesForLanguage:lang];
    for (NppApiEntry *e in api) {
        NSString *name = e.name;
        if (name.length && [name.lowercaseString hasPrefix:lowerPrefix]) {
            if (![set containsObject:name]) { [set addObject:name]; [ordered addObject:name]; }
        }
    }
    // Language keywords.
    for (NSString *kwName in lang.keywords) {
        NSString *words = lang.keywords[kwName];
        for (NSString *w in [words componentsSeparatedByString:@" "]) {
            if (w.length && [w.lowercaseString hasPrefix:lowerPrefix]) {
                if (![set containsObject:w]) { [set addObject:w]; [ordered addObject:w]; }
            }
        }
    }
    // Local identifiers from the document when no API is available or the document is modest in size.
    if (api.count == 0 || [self textLength] < 300000) {
        NSString *docText = [self text];
        if (docText.length < 400000) {
            NSError *err = nil;
            NSRegularExpression *re = [NSRegularExpression regularExpressionWithPattern:@"[A-Za-z_][A-Za-z0-9_]{2,}" options:0 error:&err];
            if (re) {
                NSArray<NSTextCheckingResult *> *matches = [re matchesInString:docText options:0 range:NSMakeRange(0, docText.length)];
                NSUInteger limit = MIN(matches.count, (NSUInteger)4000);
                for (NSUInteger i = 0; i < limit && ordered.count < 1200; i++) {
                    NSRange r = matches[i].range;
                    if (r.length > 64) continue;
                    NSString *w = [docText substringWithRange:r];
                    if (![w.lowercaseString hasPrefix:lowerPrefix]) continue;
                    if (![set containsObject:w]) { [set addObject:w]; [ordered addObject:w]; }
                }
            }
        }
    }
    if (ordered.count == 0) return;
    if (ordered.count > 1) {
        [ordered sortUsingSelector:@selector(localizedCaseInsensitiveCompare:)];
    }
    NSString *list = [ordered componentsJoinedByString:@" "];
    NSData *listData = [list dataUsingEncoding:NSUTF8StringEncoding];
    std::string listStr((const char *)listData.bytes, listData.length);
    [self msg:SCI_AUTOCSHOW wParam:(uptr_t)prefixLen lParam:(sptr_t)listStr.c_str()];
}

#pragma mark Notifications

- (void)notification:(SCNotification *)scn {
    if (![NSThread isMainThread]) {
        SCNotification copy = *scn;
        dispatch_async(dispatch_get_main_queue(), ^{
            [self handleNotification:&copy];
        });
        return;
    }
    [self handleNotification:scn];
}

- (void)handleNotification:(const SCNotification *)scn {
    id<NppEditorDelegate> delegate = self.delegate;
    switch (scn->nmhdr.code) {
        case SCN_UPDATEUI: {
            if (scn->updated & SC_UPDATE_CONTENT) {
                [self updateLineNumberWidth];
            }
            if (scn->updated & (SC_UPDATE_SELECTION | SC_UPDATE_CONTENT)) {
                [self updateSmartHighlight];
            }
            [delegate editorDidUpdateUI:self updated:scn->updated];
            break;
        }
        case SCN_MODIFIED: {
            if (scn->modificationType & (SC_MOD_INSERTTEXT | SC_MOD_DELETETEXT)) {
                [self updateLineNumberWidth];
                [delegate editorDidModify:self];
            }
            break;
        }
        case SCN_SAVEPOINTLEFT: {
            [delegate editor:self savePointChanged:NO];
            break;
        }
        case SCN_SAVEPOINTREACHED: {
            [delegate editor:self savePointChanged:YES];
            break;
        }
        case SCN_CHARADDED: {
            [delegate editor:self charAdded:scn->ch];
            [self showAutocompleteForChar:scn->ch];
            break;
        }
        case SCN_MARGINCLICK: {
            NSInteger line = (NSInteger)[self msg:SCI_LINEFROMPOSITION wParam:(uptr_t)scn->position lParam:0];
            if (scn->margin == 1) {
                int markers = (int)[self msg:SCI_MARKERGET wParam:(uptr_t)line lParam:0];
                if (markers & (1 << kBookmarkMarker)) {
                    [self msg:SCI_MARKERDELETE wParam:(uptr_t)line lParam:kBookmarkMarker];
                } else {
                    [self msg:SCI_MARKERADD wParam:(uptr_t)line lParam:kBookmarkMarker];
                }
            } else if (scn->margin == 3) {
                [self msg:SCI_TOGGLEFOLD wParam:(uptr_t)line lParam:0];
            }
            [delegate editor:self marginClicked:scn->margin position:scn->position modifiers:scn->modifiers];
            break;
        }
        case SCN_ZOOM: {
            [delegate editorZoomChanged:self];
            break;
        }
        case SCN_MACRORECORD: {
            if (_recordingMacro) {
                if (!_macroActions) _macroActions = [NSMutableArray array];
                if (_macroActions.count < 100000) {
                    NSMutableDictionary *action = [@{
                        @"message": @(scn->message),
                        @"wParam": @((unsigned long long)scn->wParam),
                        @"lParam": @((long long)scn->lParam),
                    } mutableCopy];
                    // Text pointers recorded by Scintilla are transient; keep a copy of the text.
                    if (scn->lParam && (scn->message == SCI_REPLACESEL || scn->message == SCI_ADDTEXT ||
                                        scn->message == SCI_INSERTTEXT || scn->message == SCI_APPENDTEXT)) {
                        const char *ptr = (const char *)scn->lParam;
                        if (scn->message == SCI_REPLACESEL) {
                            action[@"text"] = [NSString stringWithUTF8String:ptr] ?: @"";
                        } else {
                            NSData *d = [NSData dataWithBytes:ptr length:(NSUInteger)scn->wParam];
                            NSString *s = [[NSString alloc] initWithData:d encoding:NSUTF8StringEncoding];
                            if (s) action[@"text"] = s;
                        }
                    }
                    [_macroActions addObject:action];
                }
            }
            break;
        }
        default:
            break;
    }
}

#pragma mark - Macro

- (void)startMacroRecording {
    _recordingMacro = YES;
    _macroActions = [NSMutableArray array];
    [self msg:SCI_STARTRECORD wParam:0 lParam:0];
}

- (void)stopMacroRecording {
    if (!_recordingMacro) return;
    [self msg:SCI_STOPRECORD wParam:0 lParam:0];
    _recordingMacro = NO;
}

- (BOOL)isRecordingMacro {
    return _recordingMacro;
}

- (NSInteger)macroActionCount {
    return (NSInteger)_macroActions.count;
}

- (BOOL)playMacro {
    if (_recordingMacro || _macroActions.count == 0) return NO;
    NSArray<NSDictionary *> *actions = [_macroActions copy];
    for (NSDictionary *action in actions) {
        unsigned int message = [action[@"message"] unsignedIntValue];
        uptr_t wParam = (uptr_t)[action[@"wParam"] unsignedLongLongValue];
        sptr_t lParam = (sptr_t)[action[@"lParam"] longLongValue];
        NSString *text = action[@"text"];
        if (text != nil) {
            NSData *utf8 = [text dataUsingEncoding:NSUTF8StringEncoding];
            std::string copy((const char *)utf8.bytes, utf8.length);
            lParam = (sptr_t)copy.c_str();
            if (message != SCI_REPLACESEL) {
                wParam = (uptr_t)utf8.length;
            }
        }
        [self msg:message wParam:wParam lParam:lParam];
    }
    return YES;
}

- (void)playMacroRepeated:(NSInteger)count {
    for (NSInteger i = 0; i < count; i++) {
        if (![self playMacro]) break;
    }
}

- (BOOL)saveMacroToPath:(NSString *)path {
    if (!_macroActions) _macroActions = [NSMutableArray array];
    NSData *data = [NSJSONSerialization dataWithJSONObject:_macroActions options:NSJSONWritingPrettyPrinted error:nil];
    if (!data) return NO;
    return [data writeToFile:path atomically:YES];
}

- (BOOL)loadMacroFromPath:(NSString *)path {
    NSData *data = [NSData dataWithContentsOfFile:path];
    if (!data) return NO;
    id obj = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
    if (![obj isKindOfClass:[NSArray class]]) return NO;
    _macroActions = [NSMutableArray arrayWithArray:(NSArray *)obj];
    return YES;
}

@end
