#import "NppConfig.h"
#import "ScintillaView.h"

#include "Scintilla.h"
#include "SciLexer.h"
#include "ILexer.h"
#include "Lexilla.h"

#include <vector>
#include <string>
#include <unordered_map>

struct NppLangRow {
    const char *name;
    const char *shortName;
    const char *longName;
    const char *lexerName;
};

#import "NppLangTable.h"

#pragma mark - Helpers

static int keywordIndexFromName(NSString *name) {
    if (!name.length) return -1;
    static NSDictionary<NSString *, NSNumber *> *map;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        map = @{
            @"instre1": @0, @"instre2": @1,
            @"type1": @2, @"type2": @3, @"type3": @4, @"type4": @5,
            @"type5": @6, @"type6": @7, @"type7": @8,
            @"substyle1": @9, @"substyle2": @10, @"substyle3": @11, @"substyle4": @12,
            @"substyle5": @13, @"substyle6": @14, @"substyle7": @15, @"substyle8": @16,
        };
    });
    NSNumber *n = map[name];
    if (n) return n.intValue;
    if (name.length == 1) {
        unichar c = [name characterAtIndex:0];
        if (c >= '0' && c <= '8') return c - '0';
    }
    return -1;
}

static NSString *mapFontName(NSString *name) {
    if (!name.length) return nil;
    static NSDictionary<NSString *, NSString *> *substitutions;
    static NSMutableDictionary<NSString *, NSString *> *cache;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        substitutions = @{
            @"Consolas": @"Menlo",
            @"Courier New": @"Menlo",
            @"Courier": @"Menlo",
            @"DejaVu Sans Mono": @"Menlo",
            @"Lucida Console": @"Menlo",
            @"Terminal": @"Menlo",
            @"Fixedsys": @"Menlo",
            @"Monaco": @"Monaco",
            @"SF Mono": @"Menlo",
        };
        cache = [NSMutableDictionary dictionary];
    });
    NSString *mapped = substitutions[name] ?: name;
    @synchronized (cache) {
        NSString *cached = cache[mapped];
        if (cached) return cached.length ? cached : nil;
        NSFont *font = [NSFont fontWithName:mapped size:12.0];
        NSString *result = font ? mapped : @"";
        cache[mapped] = result;
        return result.length ? result : nil;
    }
}

#pragma mark - NppStyle

@implementation NppStyle
- (instancetype)init {
    if ((self = [super init])) {
        _keywordClass = -1;
        _fontSize = 0;
    }
    return self;
}
+ (int)colourFromHex:(NSString *)hex {
    if (!hex) return 0;
    NSString *s = [hex stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if ([s hasPrefix:@"#"]) s = [s substringFromIndex:1];
    if (s.length == 8) s = [s substringFromIndex:2]; // AARRGGBB style
    if (s.length != 6) return 0;
    unsigned int v = 0;
    NSScanner *scanner = [NSScanner scannerWithString:s];
    if (![scanner scanHexInt:&v]) return 0;
    return (int)(v & 0xFFFFFF);
}
+ (int)scintillaColourFromRGB:(int)rgb {
    int r = (rgb >> 16) & 0xFF;
    int g = (rgb >> 8) & 0xFF;
    int b = rgb & 0xFF;
    // Scintilla's Colour on Cocoa is 0x00BBGGRR.
    return (b << 16) | (g << 8) | r;
}
- (int)fgColourScintilla { return [NppStyle scintillaColourFromRGB:self.fgRGB]; }
- (int)bgColourScintilla { return [NppStyle scintillaColourFromRGB:self.bgRGB]; }
@end

@implementation NppLexerStyles
- (instancetype)init {
    if ((self = [super init])) {
        _styles = [NSMutableDictionary dictionary];
    }
    return self;
}
@end

@implementation NppLanguage
- (NSString *)commentLineLabel {
    if (self.commentStart.length && self.commentEnd.length)
        return [NSString stringWithFormat:@"%@ ... %@", self.commentStart, self.commentEnd];
    if (self.commentLine.length)
        return self.commentLine;
    return @"";
}
- (NSString *)keywordListForClass:(int)index {
    static NSArray<NSString *> *names;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        names = @[@"instre1", @"instre2", @"type1", @"type2", @"type3", @"type4",
                  @"type5", @"type6", @"type7", @"substyle1", @"substyle2", @"substyle3",
                  @"substyle4", @"substyle5", @"substyle6", @"substyle7", @"substyle8"];
    });
    if (index < 0 || index >= (int)names.count) return nil;
    return self.keywords[names[index]];
}
@end

@implementation NppApiParam
@end

@implementation NppApiEntry
- (instancetype)init {
    if ((self = [super init])) {
        _params = @[];
        _retVal = @"";
    }
    return self;
}
@end

#pragma mark - NppConfig

@interface NppConfig ()
@property (nonatomic, readwrite) NSArray<NppLanguage *> *languages;
@property (nonatomic, readwrite) NSArray<NSString *> *themeNames;
@property (nonatomic, readwrite) NSDictionary<NSString *, NppLexerStyles *> *lexerStyles;
@property (nonatomic, readwrite) NSDictionary<NSString *, NppStyle *> *globalWidgetStyles;
@property (nonatomic, readwrite) NSDictionary<NSString *, NppStyle *> *themeGlobalWidgetStyles;
@property (nonatomic, readwrite) NSDictionary<NSString *, NppLexerStyles *> *themeLexerStyles;
@property (nonatomic, readwrite) NSArray<NSDictionary *> *userLanguages;
@property (nonatomic, strong) NSMutableDictionary<NSString *, NppLanguage *> *languagesByName;
@property (nonatomic, strong) NSMutableDictionary<NSString *, NppLanguage *> *languagesByExt;
@property (nonatomic, strong) NSMutableDictionary<NSString *, NppLanguage *> *languagesByLexer;
@property (nonatomic, strong) NSMutableDictionary<NSString *, NSArray<NppApiEntry *> *> *apiCache;
@property (nonatomic, strong) NSMutableDictionary<NSString *, NSDictionary *> *themeCache;
@property (nonatomic, copy) NSString *resourcesRoot;
@end

@implementation NppConfig

+ (instancetype)sharedConfig {
    static NppConfig *shared;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        shared = [[NppConfig alloc] init];
        [shared registerDefaults];
        [shared loadResources];
    });
    return shared;
}

- (instancetype)init {
    if ((self = [super init])) {
        _languages = @[];
        _themeNames = @[];
        _lexerStyles = @{};
        _globalWidgetStyles = @{};
        _themeGlobalWidgetStyles = @{};
        _themeLexerStyles = @{};
        _userLanguages = @[];
        _languagesByName = [NSMutableDictionary dictionary];
        _languagesByExt = [NSMutableDictionary dictionary];
        _languagesByLexer = [NSMutableDictionary dictionary];
        _apiCache = [NSMutableDictionary dictionary];
        _themeCache = [NSMutableDictionary dictionary];
    }
    return self;
}

- (void)registerDefaults {
    NSUserDefaults *d = [NSUserDefaults standardUserDefaults];
    [d registerDefaults:@{
        @"DefaultFontName": @"Menlo",
        @"DefaultFontSize": @13,
        @"ThemeName": @"DarkModeDefault",
        @"DefaultLanguageName": @"normal",
        @"WordWrap": @NO,
        @"ShowLineNumbers": @YES,
        @"ShowSymbolMargin": @YES,
        @"ShowWhitespace": @NO,
        @"ShowEOL": @NO,
        @"AutoCompleteEnabled": @YES,
        @"AutoCloseBrackets": @NO,
        @"SmartHighlighting": @YES,
        @"RememberSession": @YES,
        @"BackupOnSave": @NO,
        @"AlwaysOnTop": @NO,
        @"SmoothFont": @YES,
        @"ShowIndentGuides": @YES,
        @"TabSize": @4,
        @"UseSpacesInsteadOfTabs": @NO,
        @"RecentFiles": @[],
        @"SessionFiles": @[],
    }];
}

- (NSString *)resourcesPath {
    if (_resourcesRoot) return _resourcesRoot;
    NSString *res = [[NSBundle mainBundle] resourcePath];
    if (res) _resourcesRoot = res;
    return _resourcesRoot;
}
- (NSString *)themesPath {
    return [[self resourcesPath] stringByAppendingPathComponent:@"themes"];
}

#pragma mark XML helpers

static NSArray<NSXMLElement *> *elements(NSXMLElement *root, NSString *xpath) {
    NSError *err = nil;
    NSArray *nodes = [root nodesForXPath:xpath error:&err];
    NSMutableArray *result = [NSMutableArray array];
    for (NSXMLNode *node in nodes) {
        if (node.kind == NSXMLElementKind) [result addObject:(NSXMLElement *)node];
    }
    return result;
}

static NSString *attr(NSXMLElement *el, NSString *name) {
    NSString *value = [[el attributeForName:name] stringValue];
    return value ?: @"";
}

// Returns the document; keep it alive while querying nodes (XPath on a detached
// root element fails once its owning NSXMLDocument has been released).
static NSXMLDocument *loadXMLDoc(NSString *path) {
    NSData *data = [NSData dataWithContentsOfFile:path];
    if (!data) return nil;
    NSError *err = nil;
    NSXMLDocument *doc = [[NSXMLDocument alloc] initWithData:data options:0 error:&err];
    if (!doc) {
        NSLog(@"NppConfig: failed to parse %@: %@", path, err);
        return nil;
    }
    return doc;
}

static NppStyle *parseStyleElement(NSXMLElement *el, BOOL isWidget) {
    NppStyle *s = [[NppStyle alloc] init];
    s.styleID = attr(el, @"styleID").intValue;
    NSString *fg = attr(el, @"fgColor");
    NSString *bg = attr(el, @"bgColor");
    if (fg.length) { s.hasFg = YES; s.fgRGB = [NppStyle colourFromHex:fg]; }
    if (bg.length) { s.hasBg = YES; s.bgRGB = [NppStyle colourFromHex:bg]; }
    NSString *fontName = attr(el, @"fontName");
    if (fontName.length) s.fontName = fontName;
    NSString *fontStyle = attr(el, @"fontStyle");
    if (fontStyle.length) { s.hasFontStyle = YES; s.fontStyle = fontStyle.intValue; }
    NSString *fontSize = attr(el, @"fontSize");
    if (fontSize.length) s.fontSize = fontSize.intValue;
    if (isWidget) {
        s.widgetName = attr(el, @"name");
    } else {
        s.keywordClass = keywordIndexFromName(attr(el, @"keywordClass"));
    }
    return s;
}

static NSDictionary<NSString *, NppLexerStyles *> *parseLexerStyles(NSXMLElement *root, NSDictionary<NSString *, NSString *> **outDescriptions) {
    NSMutableDictionary *result = [NSMutableDictionary dictionary];
    NSMutableDictionary *descs = [NSMutableDictionary dictionary];
    for (NSXMLElement *lt in elements(root, @"//LexerType")) {
        NppLexerStyles *ls = [[NppLexerStyles alloc] init];
        ls.name = attr(lt, @"name");
        ls.desc = attr(lt, @"desc");
        descs[ls.name] = ls.desc;
        for (NSXMLElement *ws in elements(lt, @"./WordsStyle")) {
            NppStyle *style = parseStyleElement(ws, NO);
            if (style) ls.styles[@(style.styleID)] = style;
        }
        if (ls.name.length) result[ls.name] = ls;
    }
    if (outDescriptions) *outDescriptions = descs;
    return result;
}

static NSDictionary<NSString *, NppStyle *> *parseGlobalStyles(NSXMLElement *root) {
    NSMutableDictionary *result = [NSMutableDictionary dictionary];
    for (NSXMLElement *ws in elements(root, @"//GlobalStyles/WidgetStyle")) {
        NppStyle *style = parseStyleElement(ws, YES);
        if (style.widgetName.length) result[style.widgetName] = style;
    }
    return result;
}

#pragma mark Loading

- (void)loadResources {
    NSString *root = [self resourcesPath];
    [self loadLanguagesFrom:[root stringByAppendingPathComponent:@"langs.model.xml"]];
    [self loadStylesFrom:[root stringByAppendingPathComponent:@"stylers.model.xml"]];
    [self loadThemesFrom:[self themesPath]];
    [self loadUserDefinedLanguagesFrom:[root stringByAppendingPathComponent:@"userDefineLangs"]];
}

- (void)loadLanguagesFrom:(NSString *)path {
    NSXMLDocument *doc = loadXMLDoc(path);
    NSXMLElement *root = doc.rootElement;
    // Table lookup by model name.
    NSMutableDictionary<NSString *, NSDictionary *> *table = [NSMutableDictionary dictionary];
    for (size_t i = 0; i < kLangTableCount; i++) {
        table[@(kLangTable[i].name)] = @{
            @"short": @(kLangTable[i].shortName),
            @"long": @(kLangTable[i].longName),
            @"lexer": @(kLangTable[i].lexerName),
        };
    }
    NSMutableArray *langs = [NSMutableArray array];
    [self.languagesByName removeAllObjects];
    [self.languagesByExt removeAllObjects];
    [self.languagesByLexer removeAllObjects];

    NSArray<NSXMLElement *> *nodes = root ? elements(root, @"//Language") : @[];
    for (NSXMLElement *el in nodes) {
        NSString *name = attr(el, @"name");
        if (!name.length) continue;
        NppLanguage *lang = [[NppLanguage alloc] init];
        lang.name = name;
        NSDictionary *row = table[name];
        NSString *shortName = row[@"short"];
        NSString *longName = row[@"long"];
        NSString *lexerName = row[@"lexer"];
        lang.displayName = shortName.length ? shortName : name;
        lang.longName = longName.length ? longName : lang.displayName;
        lang.lexerName = lexerName.length ? lexerName : name;
        NSString *ext = attr(el, @"ext");
        NSMutableArray *extensions = [NSMutableArray array];
        for (NSString *e in [ext componentsSeparatedByCharactersInSet:[NSCharacterSet whitespaceCharacterSet]]) {
            if (e.length) [extensions addObject:e.lowercaseString];
        }
        lang.extensions = extensions;
        lang.commentLine = attr(el, @"commentLine");
        lang.commentStart = attr(el, @"commentStart");
        lang.commentEnd = attr(el, @"commentEnd");
        lang.keywords = [NSMutableDictionary dictionary];
        for (NSXMLElement *kw in elements(el, @"./Keywords")) {
            NSString *kwName = attr(kw, @"name");
            NSString *text = kw.stringValue ?: @"";
            // normalise whitespace/newlines
            NSArray *parts = [text componentsSeparatedByCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
            NSMutableArray *clean = [NSMutableArray array];
            for (NSString *p in parts) if (p.length) [clean addObject:p];
            if (kwName.length) lang.keywords[kwName] = [clean componentsJoinedByString:@" "];
        }
        [langs addObject:lang];
        self.languagesByName[name] = lang;
        if (!self.languagesByLexer[lang.lexerName]) self.languagesByLexer[lang.lexerName] = lang;
        for (NSString *e in extensions) {
            if (!self.languagesByExt[e]) self.languagesByExt[e] = lang;
        }
    }
    self.languages = langs;

    // Extra languages that Notepad++ knows about but that are not in the model file (External/User defined).
    NppLanguage *ext = [[NppLanguage alloc] init];
    ext.name = @"ext";
    ext.displayName = @"External";
    ext.longName = @"External";
    ext.lexerName = @"null";
    ext.extensions = @[];
    ext.commentLine = @"";
    ext.commentStart = @"";
    ext.commentEnd = @"";
    ext.keywords = [NSMutableDictionary dictionary];
    self.languagesByName[@"ext"] = ext;
    // Markdown: Notepad++ ships a preinstalled Markdown UDL; on the Lexilla engine we
    // provide native Markdown highlighting (SCLEX_MARKDOWN) with the standard extensions.
    if (!self.languagesByName[@"markdown"]) {
        NppLanguage *md = [[NppLanguage alloc] init];
        md.name = @"markdown";
        md.displayName = @"Markdown";
        md.longName = @"Markdown file";
        md.lexerName = @"markdown";
        md.extensions = @[@"md", @"markdown", @"mdown", @"mkd", @"mdx"];
        md.commentLine = @"";
        md.commentStart = @"<!--";
        md.commentEnd = @"-->";
        md.keywords = [NSMutableDictionary dictionary];
        self.languagesByName[@"markdown"] = md;
        self.languagesByExt[@"md"] = md;
        self.languagesByExt[@"markdown"] = md;
        self.languagesByExt[@"mdown"] = md;
        self.languagesByExt[@"mkd"] = md;
        self.languagesByExt[@"mdx"] = md;
        langs = [langs arrayByAddingObject:md];
    }
    self.languages = [langs arrayByAddingObject:ext];

    if (!self.languagesByName[@"normal"]) {
        // Defensive: ensure plain text language exists.
        NppLanguage *normal = [[NppLanguage alloc] init];
        normal.name = @"normal";
        normal.displayName = @"Normal text";
        normal.longName = @"Normal text file";
        normal.lexerName = @"null";
        normal.extensions = @[@"txt"];
        normal.commentLine = @"";
        normal.commentStart = @"";
        normal.commentEnd = @"";
        normal.keywords = [NSMutableDictionary dictionary];
        self.languagesByName[@"normal"] = normal;
        self.languages = @[normal];
    }
}

- (void)loadStylesFrom:(NSString *)path {
    NSXMLDocument *doc = loadXMLDoc(path);
    NSXMLElement *root = doc.rootElement;
    if (!root) {
        self.lexerStyles = @{};
        self.globalWidgetStyles = @{};
        return;
    }
    self.lexerStyles = parseLexerStyles(root, NULL);
    self.globalWidgetStyles = parseGlobalStyles(root);
}

- (void)loadThemesFrom:(NSString *)dir {
    NSMutableArray *names = [NSMutableArray arrayWithObject:@"Default"];
    NSFileManager *fm = [NSFileManager defaultManager];
    NSArray *files = [fm contentsOfDirectoryAtPath:dir error:nil];
    for (NSString *f in [files sortedArrayUsingSelector:@selector(localizedCaseInsensitiveCompare:)]) {
        if ([[f pathExtension].lowercaseString isEqualToString:@"xml"]) {
            [names addObject:[f stringByDeletingPathExtension]];
        }
    }
    self.themeNames = names;
}

- (NSDictionary *)themeWithName:(NSString *)name {
    if (!name.length || [name isEqualToString:@"Default"]) return nil;
    @synchronized (self.themeCache) {
        NSDictionary *cached = self.themeCache[name];
        if (cached) return cached.count ? cached : nil;
        NSString *path = [[self themesPath] stringByAppendingPathComponent:[name stringByAppendingPathExtension:@"xml"]];
        NSXMLDocument *doc = loadXMLDoc(path);
        NSXMLElement *root = doc.rootElement;
        if (!root) {
            self.themeCache[name] = @{};
            return nil;
        }
        NSMutableDictionary *theme = [NSMutableDictionary dictionary];
        theme[@"lexers"] = parseLexerStyles(root, NULL);
        theme[@"globals"] = parseGlobalStyles(root);
        self.themeCache[name] = theme;
        return theme;
    }
}

- (void)loadUserDefinedLanguagesFrom:(NSString *)dir {
    NSMutableArray *result = [NSMutableArray array];
    NSArray *files = [[NSFileManager defaultManager] contentsOfDirectoryAtPath:dir error:nil];
    for (NSString *f in [files sortedArrayUsingSelector:@selector(localizedCaseInsensitiveCompare:)]) {
        if (![f.pathExtension.lowercaseString isEqualToString:@"xml"]) continue;
        NSXMLDocument *doc = loadXMLDoc([dir stringByAppendingPathComponent:f]);
        NSXMLElement *root = doc.rootElement;
        if (!root) continue;
        NSString *name = nil, *ext = nil;
        NSXMLElement *udl = [[root nodesForXPath:@"//UserLang" error:nil] firstObject];
        (void)udl;
        NSArray *names = [root nodesForXPath:@"//UserLang/@name" error:nil];
        NSArray *exts = [root nodesForXPath:@"//UserLang/@ext" error:nil];
        if (names.count) name = [names.firstObject stringValue];
        if (exts.count) ext = [exts.firstObject stringValue];
        if (name.length) {
            [result addObject:@{@"name": name, @"ext": ext ?: @"", @"path": [dir stringByAppendingPathComponent:f]}];
        }
    }
    self.userLanguages = result;
}

#pragma mark Lookup

- (BOOL)hasLexerNamed:(NSString *)name {
    if (!name.length) return NO;
    ILexer5 *lexer = CreateLexer(name.UTF8String);
    if (!lexer) return NO;
    return YES;
}

- (NppLanguage *)languageNamed:(NSString *)name {
    return self.languagesByName[name];
}
- (NppLanguage *)normalLanguage {
    return self.languagesByName[@"normal"] ?: self.languages.firstObject;
}
- (NppLanguage *)languageForLexer:(NSString *)lexerName {
    return self.languagesByLexer[lexerName];
}
- (NppLanguage *)languageForExtension:(NSString *)ext {
    if (!ext.length) return nil;
    return self.languagesByExt[ext.lowercaseString];
}
- (NppLanguage *)languageForFileName:(NSString *)fileName {
    if (!fileName.length) return nil;
    NSString *base = fileName.lastPathComponent;
    NSString *lower = base.lowercaseString;
    // Special file names (not strictly extension based).
    NSDictionary *special = @{
        @"makefile": @"makefile", @"gnumakefile": @"makefile",
        @"cmakelists.txt": @"cmake",
        @"sconstruct": @"python", @"sconscript": @"python", @"wscript": @"python",
        @"rakefile": @"ruby", @"vagrantfile": @"ruby",
        @"crontab": @"bash", @"pkgbuild": @"bash", @"apkbuild": @"bash",
        @".bashrc": @"bash", @".bash_profile": @"bash", @".zshrc": @"bash", @".profile": @"bash",
        @".gitignore": @"props", @".gitconfig": @"props",
    };
    NSString *specialLang = special[lower];
    if (specialLang) return self.languagesByName[specialLang];
    NSString *ext = base.pathExtension;
    if (ext.length) {
        NppLanguage *lang = self.languagesByExt[ext.lowercaseString];
        if (lang) return lang;
    }
    // Try matching suffix against compound extensions (e.g. *.d.ts? handled by ext).
    if ([lower hasSuffix:@".d.ts"]) return self.languagesByName[@"typescript"];
    return nil;
}

#pragma mark Styling

- (NSDictionary<NSNumber *, NppStyle *> *)effectiveGlobalStyles {
    NSMutableDictionary *result = [self.globalWidgetStyles mutableCopy];
    NSDictionary *theme = [self themeWithName:self.themeName];
    NSDictionary *themeGlobals = theme[@"globals"];
    if (themeGlobals.count) {
        for (NSString *key in themeGlobals) {
            NppStyle *t = themeGlobals[key];
            NppStyle *d = result[key];
            if (d) {
                // Theme entries may omit fields; inherit when empty.
                NppStyle *merged = [[NppStyle alloc] init];
                merged.widgetName = key;
                merged.styleID = t.styleID ?: d.styleID;
                merged.hasFg = t.hasFg ?: d.hasFg;
                merged.fgRGB = t.hasFg ? t.fgRGB : d.fgRGB;
                merged.hasBg = t.hasBg ?: d.hasBg;
                merged.bgRGB = t.hasBg ? t.bgRGB : d.bgRGB;
                merged.fontName = t.fontName.length ? t.fontName : d.fontName;
                merged.hasFontStyle = t.hasFontStyle ?: d.hasFontStyle;
                merged.fontStyle = t.hasFontStyle ? t.fontStyle : d.fontStyle;
                merged.fontSize = t.fontSize ?: d.fontSize;
                result[key] = merged;
            } else {
                result[key] = t;
            }
        }
    }
    return result;
}

- (NppStyle *)globalStyleNamed:(NSString *)name {
    return [self effectiveGlobalStyles][name];
}

- (void)applyGlobalStylesToView:(NSView *)view {
    ScintillaView *sv = (ScintillaView *)view;
    NSDictionary<NSString *, NppStyle *> *g = [self effectiveGlobalStyles];
    NSString *fontName = self.defaultFontName.length ? self.defaultFontName : @"Menlo";
    int fontSize = (int)MAX(6, self.defaultFontSize);

    // Global Scintilla styles keyed by widget style.
    struct { const char *widget; int styleID; BOOL useFont; } styleMap[] = {
        {"Indent guideline style", STYLE_INDENTGUIDE, NO},
        {"Brace highlight style", STYLE_BRACELIGHT, YES},
        {"Bad brace colour", STYLE_BRACEBAD, YES},
        {"Line number margin", STYLE_LINENUMBER, YES},
        {"CallTip", STYLE_CALLTIP, YES},
    };
    for (size_t i = 0; i < sizeof(styleMap)/sizeof(styleMap[0]); i++) {
        NppStyle *s = g[[NSString stringWithUTF8String:styleMap[i].widget]];
        if (!s) continue;
        int sid = styleMap[i].styleID;
        if (s.hasFg) [sv message:SCI_STYLESETFORE wParam:sid lParam:s.fgColourScintilla];
        if (s.hasBg) [sv message:SCI_STYLESETBACK wParam:sid lParam:s.bgColourScintilla];
        if (styleMap[i].useFont || sid == STYLE_LINENUMBER) {
            [sv message:SCI_STYLESETFONT wParam:sid lParam:(sptr_t)[fontName UTF8String]];
            [sv message:SCI_STYLESETSIZE wParam:sid lParam:fontSize];
        }
        [sv message:SCI_STYLESETBOLD wParam:sid lParam:(s.hasFontStyle && (s.fontStyle & 1)) ? 1 : 0];
        [sv message:SCI_STYLESETITALIC wParam:sid lParam:(s.hasFontStyle && (s.fontStyle & 2)) ? 1 : 0];
    }

    NppStyle *defaultStyle = g[@"Default Style"];
    int caretLineColor = -1, selBg = -1, selFg = -1, caretColor = -1, wsColor = -1, foldBg = -1, foldFg = -1;
    if (defaultStyle) {
        if (defaultStyle.hasBg) {
            [sv message:SCI_STYLESETBACK wParam:STYLE_DEFAULT lParam:defaultStyle.bgColourScintilla];
            [sv message:SCI_STYLESETBACK wParam:0 lParam:defaultStyle.bgColourScintilla];
        }
        if (defaultStyle.hasFg) {
            [sv message:SCI_STYLESETFORE wParam:STYLE_DEFAULT lParam:defaultStyle.fgColourScintilla];
            [sv message:SCI_STYLESETFORE wParam:0 lParam:defaultStyle.fgColourScintilla];
        }
        [sv message:SCI_STYLESETFONT wParam:STYLE_DEFAULT lParam:(sptr_t)[fontName UTF8String]];
        [sv message:SCI_STYLESETSIZE wParam:STYLE_DEFAULT lParam:fontSize];
        [sv message:SCI_STYLESETFONT wParam:0 lParam:(sptr_t)[fontName UTF8String]];
        [sv message:SCI_STYLESETSIZE wParam:0 lParam:fontSize];
    }

    NppStyle *s;
    if ((s = g[@"Current line background colour"]) && s.hasBg) {
        caretLineColor = s.bgColourScintilla;
        [sv message:SCI_SETCARETLINEBACK wParam:caretLineColor lParam:0];
        [sv message:SCI_SETCARETLINEVISIBLE wParam:1 lParam:0];
    }
    if ((s = g[@"Selected text colour"])) {
        [sv message:SCI_SETSELFORE wParam:0 lParam:0];
        if (s.hasBg) { selBg = s.bgColourScintilla; [sv message:SCI_SETSELBACK wParam:1 lParam:selBg]; }
    }
    if ((s = g[@"Multi-selected text color"]) && s.hasBg) {
        [sv message:SCI_SETADDITIONALSELBACK wParam:1 lParam:s.bgColourScintilla];
    }
    if ((s = g[@"Caret colour"]) && s.hasFg) {
        caretColor = s.fgColourScintilla;
        [sv message:SCI_SETCARETFORE wParam:caretColor lParam:0];
    }
    if ((s = g[@"Line number margin"])) {
        if (s.hasBg) {
            [sv message:SCI_SETMARGINBACKN wParam:0 lParam:s.bgColourScintilla];
        }
    }
    if ((s = g[@"Bookmark margin"]) && s.hasBg) {
        [sv message:SCI_SETMARGINBACKN wParam:1 lParam:s.bgColourScintilla];
    } else {
        NppStyle *ln = g[@"Line number margin"];
        if (ln && ln.hasBg) [sv message:SCI_SETMARGINBACKN wParam:1 lParam:ln.bgColourScintilla];
    }
    if ((s = g[@"Change History margin"]) && s.hasBg) {
        [sv message:SCI_SETMARGINBACKN wParam:2 lParam:s.bgColourScintilla];
    } else {
        NppStyle *ln = g[@"Line number margin"];
        if (ln && ln.hasBg) [sv message:SCI_SETMARGINBACKN wParam:2 lParam:ln.bgColourScintilla];
    }
    if ((s = g[@"Fold margin"])) {
        if (s.hasBg) foldBg = s.bgColourScintilla;
        if (s.hasFg) foldFg = s.fgColourScintilla;
    }
    NppStyle *fold = g[@"Fold"];
    int foldSymbolFg = -1, foldSymbolBg = -1;
    if (fold) {
        if (fold.hasFg) foldSymbolFg = fold.fgColourScintilla;
        if (fold.hasBg) foldSymbolBg = fold.bgColourScintilla;
    }
    if (foldBg != -1) [sv message:SCI_SETMARGINBACKN wParam:3 lParam:foldBg];
    [sv message:SCI_SETFOLDMARGINCOLOUR wParam:1 lParam:(foldBg != -1 ? foldBg : 0xE9E9E9)];
    [sv message:SCI_SETFOLDMARGINHICOLOUR wParam:1 lParam:(foldBg != -1 ? foldBg : 0xE9E9E9)];

    // Caret line visibility & mode (Notepad++ highlights current line background).
    [sv message:SCI_SETCARETLINEVISIBLEALWAYS wParam:1 lParam:0];

    // Default folding markers (25..31).
    struct { int marker; int type; } foldMarkers[] = {
        {SC_MARKNUM_FOLDEROPEN, SC_MARK_BOXMINUS},
        {SC_MARKNUM_FOLDER, SC_MARK_BOXPLUS},
        {SC_MARKNUM_FOLDERSUB, SC_MARK_VLINE},
        {SC_MARKNUM_FOLDERTAIL, SC_MARK_LCORNER},
        {SC_MARKNUM_FOLDEREND, SC_MARK_BOXPLUSCONNECTED},
        {SC_MARKNUM_FOLDEROPENMID, SC_MARK_BOXMINUSCONNECTED},
        {SC_MARKNUM_FOLDERMIDTAIL, SC_MARK_TCORNER},
    };
    for (int i = 0; i < 7; i++) {
        int m = foldMarkers[i].marker;
        [sv message:SCI_MARKERDEFINE wParam:m lParam:foldMarkers[i].type];
        if (foldSymbolFg != -1) [sv message:SCI_MARKERSETFORE wParam:m lParam:foldSymbolFg];
        if (foldSymbolBg != -1) [sv message:SCI_MARKERSETBACK wParam:m lParam:foldSymbolBg];
        if (foldSymbolBg != -1) [sv message:SCI_MARKERSETBACKSELECTED wParam:m lParam:foldSymbolBg];
        if (foldSymbolFg != -1) [sv message:SCI_MARKERENABLEHIGHLIGHT wParam:m lParam:1];
    }

    if ((s = g[@"White space symbol"]) && s.hasFg) {
        wsColor = s.fgColourScintilla;
        [sv message:SCI_SETWHITESPACEFORE wParam:1 lParam:wsColor];
        [sv message:SCI_SETWHITESPACEBACK wParam:0 lParam:0];
    }
    if ((s = g[@"EOL custom color"]) && s.hasFg) {
        // Scintilla draws EOL annotations using the "white space" style; keep separate if needed.
    }

    // Indicators: smart highlighting, find marks, mark styles and search result highlights.
    struct { const char *widget; int indicator; int style; } indicators[] = {
        {"Smart Highlighting", 29, INDIC_ROUNDBOX},
        {"Find Mark Style", 31, INDIC_FULLBOX},
        {"Mark Style 1", 25, INDIC_ROUNDBOX},
        {"Mark Style 2", 24, INDIC_ROUNDBOX},
        {"Mark Style 3", 23, INDIC_ROUNDBOX},
        {"Mark Style 4", 22, INDIC_ROUNDBOX},
        {"Mark Style 5", 21, INDIC_ROUNDBOX},
        {"Find matches highlight all", 28, INDIC_ROUNDBOX},
        {"Tags match highlighting", 27, INDIC_FULLBOX},
        {"Tags attribute", 26, INDIC_FULLBOX},
    };
    for (size_t i = 0; i < sizeof(indicators)/sizeof(indicators[0]); i++) {
        NppStyle *is = g[[NSString stringWithUTF8String:indicators[i].widget]];
        if (!is || !is.hasBg) continue;
        int col = is.bgColourScintilla;
        int ind = indicators[i].indicator;
        [sv message:SCI_INDICSETSTYLE wParam:ind lParam:indicators[i].style];
        [sv message:SCI_INDICSETFORE wParam:ind lParam:col];
        [sv message:SCI_INDICSETALPHA wParam:ind lParam:90];
        [sv message:SCI_INDICSETUNDER wParam:ind lParam:1];
    }

    // Caret line etc.
    (void)caretLineColor; (void)wsColor; (void)caretColor; (void)selBg; (void)selFg;
}

- (void)applyLanguage:(NppLanguage *)language toView:(NSView *)view {
    if (!language) return;
    ScintillaView *sv = (ScintillaView *)view;
    NSString *fontName = self.defaultFontName.length ? self.defaultFontName : @"Menlo";
    int baseSize = (int)MAX(6, self.defaultFontSize);

    // 1. Base default style.
    NSDictionary<NSString *, NppStyle *> *globals = [self effectiveGlobalStyles];
    NppStyle *def = globals[@"Default Style"];
    int fgSc = def ? def.fgColourScintilla : 0;
    int bgSc = def ? def.bgColourScintilla : 0xFFFFFF;
    [sv message:SCI_STYLESETFORE wParam:STYLE_DEFAULT lParam:fgSc];
    [sv message:SCI_STYLESETBACK wParam:STYLE_DEFAULT lParam:bgSc];
    [sv message:SCI_STYLESETFONT wParam:STYLE_DEFAULT lParam:(sptr_t)[fontName UTF8String]];
    [sv message:SCI_STYLESETSIZE wParam:STYLE_DEFAULT lParam:baseSize];
    [sv message:SCI_STYLESETBOLD wParam:STYLE_DEFAULT lParam:0];
    [sv message:SCI_STYLESETITALIC wParam:STYLE_DEFAULT lParam:0];
    [sv message:SCI_STYLESETUNDERLINE wParam:STYLE_DEFAULT lParam:0];

    // 2. Install lexer.
    std::string lexerName = language.lexerName.UTF8String ?: "null";
    ILexer5 *lexer = CreateLexer(lexerName.c_str());
    if (lexer) {
        [sv message:SCI_SETILEXER wParam:0 lParam:(sptr_t)lexer];
    } else {
        // Fallback to the "null" lexer if the named lexer is unavailable.
        ILexer5 *nullLexer = CreateLexer("null");
        if (nullLexer) [sv message:SCI_SETILEXER wParam:0 lParam:(sptr_t)nullLexer];
    }
    [sv message:SCI_STYLECLEARALL wParam:0 lParam:0];

    // 3. Lexer styles: default model overridden by active theme.
    NppLexerStyles *modelLexer = self.lexerStyles[language.lexerName];
    NSDictionary *theme = [self themeWithName:self.themeName];
    NppLexerStyles *themeLexer = theme[@"lexers"][language.lexerName];
    NSMutableDictionary<NSNumber *, NppStyle *> *combined = [NSMutableDictionary dictionary];
    for (NSNumber *k in modelLexer.styles) combined[k] = modelLexer.styles[k];
    for (NSNumber *k in themeLexer.styles) combined[k] = themeLexer.styles[k];

    // Synthetic style set for Lexilla's native Markdown lexer.
    if ([language.lexerName isEqualToString:@"markdown"]) {
        int bg = def ? def.bgRGB : 0xFFFFFF;
        BOOL dark = NO;
        if (def && def.hasBg) {
            int r = (bg >> 16) & 0xFF, g = (bg >> 8) & 0xFF, b = bg & 0xFF;
            dark = (0.2126 * r + 0.7152 * g + 0.0722 * b) < 128;
        }
        NSDictionary<NSNumber *, NSNumber *> *fgMap = dark ? @{
            @(SCE_MARKDOWN_DEFAULT): @0xDCDCCC, @(SCE_MARKDOWN_LINE_BEGIN): @0xDCDCCC,
            @(SCE_MARKDOWN_STRONG1): @0xF0F9F9, @(SCE_MARKDOWN_STRONG2): @0xF0F9F9,
            @(SCE_MARKDOWN_EM1): @0xCEDF99, @(SCE_MARKDOWN_EM2): @0xCEDF99,
            @(SCE_MARKDOWN_HEADER1): @0xDFC47D, @(SCE_MARKDOWN_HEADER2): @0xDFC47D,
            @(SCE_MARKDOWN_HEADER3): @0xDFC47D, @(SCE_MARKDOWN_HEADER4): @0xDFC47D,
            @(SCE_MARKDOWN_HEADER5): @0xDFC47D, @(SCE_MARKDOWN_HEADER6): @0xDFC47D,
            @(SCE_MARKDOWN_PRECHAR): @0x8CD0D3, @(SCE_MARKDOWN_ULIST_ITEM): @0xCEDF99,
            @(SCE_MARKDOWN_OLIST_ITEM): @0xCEDF99, @(SCE_MARKDOWN_BLOCKQUOTE): @0x7F9F7F,
            @(SCE_MARKDOWN_STRIKEOUT): @0xCC9393, @(SCE_MARKDOWN_HRULE): @0x7F7F7F,
            @(SCE_MARKDOWN_LINK): @0x8CD0D3, @(SCE_MARKDOWN_CODE): @0x8CD0D3,
            @(SCE_MARKDOWN_CODE2): @0x8CD0D3, @(SCE_MARKDOWN_CODEBK): @0x8CD0D3,
        } : @{
            @(SCE_MARKDOWN_DEFAULT): @0x333333, @(SCE_MARKDOWN_LINE_BEGIN): @0x333333,
            @(SCE_MARKDOWN_STRONG1): @0x000000, @(SCE_MARKDOWN_STRONG2): @0x000000,
            @(SCE_MARKDOWN_EM1): @0x333333, @(SCE_MARKDOWN_EM2): @0x333333,
            @(SCE_MARKDOWN_HEADER1): @0x0000FF, @(SCE_MARKDOWN_HEADER2): @0x0000FF,
            @(SCE_MARKDOWN_HEADER3): @0x0000FF, @(SCE_MARKDOWN_HEADER4): @0x0000FF,
            @(SCE_MARKDOWN_HEADER5): @0x0000FF, @(SCE_MARKDOWN_HEADER6): @0x0000FF,
            @(SCE_MARKDOWN_PRECHAR): @0x006699, @(SCE_MARKDOWN_ULIST_ITEM): @0x008000,
            @(SCE_MARKDOWN_OLIST_ITEM): @0x008000, @(SCE_MARKDOWN_BLOCKQUOTE): @0x808080,
            @(SCE_MARKDOWN_STRIKEOUT): @0x808080, @(SCE_MARKDOWN_HRULE): @0xC0C0C0,
            @(SCE_MARKDOWN_LINK): @0x0000CC, @(SCE_MARKDOWN_CODE): @0x006699,
            @(SCE_MARKDOWN_CODE2): @0x006699, @(SCE_MARKDOWN_CODEBK): @0x006699,
        };
        for (NSNumber *sid in fgMap) {
            int styleID = sid.intValue;
            NppStyle *st = [[NppStyle alloc] init];
            st.styleID = styleID;
            st.hasFg = YES; st.fgRGB = fgMap[sid].intValue;
            st.hasBg = YES; st.bgRGB = bg;
            st.hasFontStyle = YES; st.fontStyle = 0;
            switch (styleID) {
                case SCE_MARKDOWN_STRONG1: case SCE_MARKDOWN_STRONG2:
                case SCE_MARKDOWN_HEADER1: case SCE_MARKDOWN_HEADER2:
                case SCE_MARKDOWN_HEADER3: case SCE_MARKDOWN_HEADER4:
                case SCE_MARKDOWN_HEADER5: case SCE_MARKDOWN_HEADER6:
                    st.fontStyle = 1; break;
                case SCE_MARKDOWN_EM1: case SCE_MARKDOWN_EM2: case SCE_MARKDOWN_STRIKEOUT:
                    st.fontStyle = 2; break;
                case SCE_MARKDOWN_LINK:
                    st.fontStyle = 4; break;
                default: break;
            }
            combined[@(styleID)] = st;
        }
    }

    NSArray<NSNumber *> *sortedIDs = [[combined allKeys] sortedArrayUsingSelector:@selector(compare:)];
    for (NSNumber *key in sortedIDs) {
        NppStyle *st = combined[key];
        int sid = st.styleID;
        if (sid < 0 || sid > STYLE_MAX) continue;
        if (st.hasFg) [sv message:SCI_STYLESETFORE wParam:sid lParam:st.fgColourScintilla];
        if (st.hasBg) [sv message:SCI_STYLESETBACK wParam:sid lParam:st.bgColourScintilla];
        if (sid != STYLE_DEFAULT) {
            NSString *styleFont = fontName;
            if (st.fontName.length) {
                NSString *mapped = mapFontName(st.fontName);
                if (mapped.length) styleFont = mapped;
            }
            int styleSize = baseSize;
            if (st.fontSize > 0) {
                int delta = (int)self.defaultFontSize - 10;
                styleSize = MAX(6, st.fontSize + (delta > 0 ? delta : 0));
            }
            if (st.fontName.length) {
                [sv message:SCI_STYLESETFONT wParam:sid lParam:(sptr_t)[styleFont UTF8String]];
            }
            if (st.fontSize > 0) {
                [sv message:SCI_STYLESETSIZE wParam:sid lParam:styleSize];
            }
        }
        if (st.hasFontStyle) {
            [sv message:SCI_STYLESETBOLD wParam:sid lParam:(st.fontStyle & 1) ? 1 : 0];
            [sv message:SCI_STYLESETITALIC wParam:sid lParam:(st.fontStyle & 2) ? 1 : 0];
            [sv message:SCI_STYLESETUNDERLINE wParam:sid lParam:(st.fontStyle & 4) ? 1 : 0];
        }
        if (st.keywordClass >= 0) {
            NSString *words = [language keywordListForClass:st.keywordClass];
            if (words.length) {
                [sv message:SCI_SETKEYWORDS wParam:st.keywordClass lParam:(sptr_t)[words UTF8String]];
            }
        }
    }

    // 4. Set all keyword lists supplied by the language even when no style referenced them.
    for (NSString *kwName in language.keywords) {
        int idx = keywordIndexFromName(kwName);
        if (idx < 0 || idx > KEYWORDSET_MAX) continue;
        NSString *words = language.keywords[kwName];
        if (words.length) {
            [sv message:SCI_SETKEYWORDS wParam:idx lParam:(sptr_t)[words UTF8String]];
        }
    }

    // 5. Global widget styles (line numbers, selection, carets, indicators...).
    [self applyGlobalStylesToView:view];

    // 6. Re-colourise the whole document.
    [sv message:SCI_COLOURISE wParam:0 lParam:-1];
}

#pragma mark APIs

- (NSArray<NppApiEntry *> *)apiEntriesForLanguage:(NppLanguage *)language {
    if (!language) return @[];
    NSString *key = language.name;
    NSArray *cached = self.apiCache[key];
    if (cached) return cached;

    NSMutableArray<NSString *> *candidates = [NSMutableArray array];
    [candidates addObject:key];
    if ([key containsString:@"."]) [candidates addObject:[key componentsSeparatedByString:@"."].firstObject];
    // Notepad++ API files use lower-case names; some language model names differ from API file names.
    NSDictionary *aliases = @{
        @"c": @"c", @"cpp": @"cpp", @"cs": @"cs", @"java": @"java", @"javascript.js": @"javascript",
        @"javascript": @"javascript", @"typescript": @"typescript", @"python": @"python", @"php": @"php",
        @"ruby": @"ruby", @"perl": @"perl", @"lua": @"lua", @"sql": @"sql", @"xml": @"xml",
        @"html": @"html", @"css": @"css", @"bash": @"bash", @"powershell": @"powershell",
        @"vb": @"vb", @"go": @"go", @"rust": @"rust", @"swift": @"swift", @"kotlin": @"kotlin",
        @"r": @"r", @"matlab": @"matlab", @"latex": @"tex", @"autoit": @"autoit", @"batch": @"batch",
        @"nsis": @"nsis", @"pascal": @"pascal", @"fortran": @"fortran", @"lisp": @"lisp",
        @"tcl": @"tcl", @"asm": @"asm", @"cmake": @"cmake", @"d": @"d", @"delphi": @"pascal",
        @"objc": @"objc", @"objectivec": @"objc", @"yaml": @"yaml", @"json": @"json",
    };
    NSString *alias = aliases[key];
    if (alias.length && ![candidates containsObject:alias]) [candidates addObject:alias];

    NSString *apisDir = [[self resourcesPath] stringByAppendingPathComponent:@"APIs"];
    NSMutableArray<NppApiEntry *> *entries = [NSMutableArray array];
    NSMutableSet<NSString *> *seen = [NSMutableSet set];
    for (NSString *cand in candidates) {
        NSString *path = [apisDir stringByAppendingPathComponent:[cand stringByAppendingPathExtension:@"xml"]];
        NSXMLDocument *doc = loadXMLDoc(path);
        NSXMLElement *root = doc.rootElement;
        if (!root) continue;
        for (NSXMLElement *kw in elements(root, @"//KeyWord")) {
            NSString *name = attr(kw, @"name");
            if (!name.length || [seen containsObject:name]) continue;
            [seen addObject:name];
            NppApiEntry *e = [[NppApiEntry alloc] init];
            e.name = name;
            e.isFunction = [attr(kw, @"func") isEqualToString:@"yes"];
            e.retVal = attr(kw, @"retVal");
            NSMutableArray *params = [NSMutableArray array];
            for (NSXMLElement *p in elements(kw, @"./Param")) {
                NppApiParam *param = [[NppApiParam alloc] init];
                param.name = attr(p, @"name");
                [params addObject:param];
            }
            e.params = params;
            [entries addObject:e];
        }
        if (entries.count) break;
    }
    self.apiCache[key] = entries;
    return entries;
}

#pragma mark Encodings

- (NSArray<NSString *> *)encodingNames {
    return @[
        @"ANSI", @"UTF-8", @"UTF-8-BOM", @"UTF-16 BE BOM", @"UTF-16 LE BOM",
        @"ISO-8859-1", @"ISO-8859-2", @"ISO-8859-3", @"ISO-8859-4", @"ISO-8859-5",
        @"ISO-8859-6", @"ISO-8859-7", @"ISO-8859-8", @"ISO-8859-9", @"ISO-8859-13",
        @"ISO-8859-14", @"ISO-8859-15", @"Windows-1250", @"Windows-1251", @"Windows-1252",
        @"Windows-1253", @"Windows-1254", @"Windows-1255", @"Windows-1256", @"Windows-1257",
        @"Windows-1258", @"Windows 949", @"KOI8-R", @"KOI8-U", @"Macintosh",
        @"Big5 (Traditional)", @"GB2312 (Simplified)", @"GBK", @"Shift-JIS", @"EUC-KR",
        @"TIS-620", @"OEM 720", @"OEM 737", @"OEM 775", @"OEM 850", @"OEM 852",
        @"OEM 855", @"OEM 857", @"OEM 858", @"OEM 860", @"OEM 861", @"OEM 862",
        @"OEM 863", @"OEM 865", @"OEM 866", @"OEM 869", @"OEM-US : CP437",
        @"ASCII", @"UTF-16 LE", @"UTF-16 BE",
    ];
}

- (BOOL)encodingHasBOM:(NSString *)encodingName {
    return [encodingName containsString:@"BOM"];
}

- (NSString *)encodingWithBOM:(NSString *)encodingName bom:(BOOL)bom {
    if ([encodingName isEqualToString:@"UTF-8"] || [encodingName isEqualToString:@"UTF-8-BOM"]) {
        return bom ? @"UTF-8-BOM" : @"UTF-8";
    }
    if ([encodingName isEqualToString:@"UTF-16 LE"] || [encodingName isEqualToString:@"UTF-16 LE BOM"]) {
        return bom ? @"UTF-16 LE BOM" : @"UTF-16 LE";
    }
    if ([encodingName isEqualToString:@"UTF-16 BE"] || [encodingName isEqualToString:@"UTF-16 BE BOM"]) {
        return bom ? @"UTF-16 BE BOM" : @"UTF-16 BE";
    }
    return encodingName;
}

static NSStringEncoding nsEncodingForName(NSString *name) {
    static NSDictionary<NSString *, NSString *> *ianaMap;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        ianaMap = @{
            @"UTF-8": @"utf-8", @"UTF-8-BOM": @"utf-8",
            @"UTF-16 LE": @"utf-16le", @"UTF-16 LE BOM": @"utf-16le",
            @"UTF-16 BE": @"utf-16be", @"UTF-16 BE BOM": @"utf-16be",
            @"ANSI": @"windows-1252", @"ASCII": @"us-ascii",
            @"ISO-8859-1": @"iso-8859-1", @"ISO-8859-2": @"iso-8859-2",
            @"ISO-8859-3": @"iso-8859-3", @"ISO-8859-4": @"iso-8859-4",
            @"ISO-8859-5": @"iso-8859-5", @"ISO-8859-6": @"iso-8859-6",
            @"ISO-8859-7": @"iso-8859-7", @"ISO-8859-8": @"iso-8859-8",
            @"ISO-8859-9": @"iso-8859-9", @"ISO-8859-13": @"iso-8859-13",
            @"ISO-8859-14": @"iso-8859-14", @"ISO-8859-15": @"iso-8859-15",
            @"Windows-1250": @"windows-1250", @"Windows-1251": @"windows-1251",
            @"Windows-1252": @"windows-1252", @"Windows-1253": @"windows-1253",
            @"Windows-1254": @"windows-1254", @"Windows-1255": @"windows-1255",
            @"Windows-1256": @"windows-1256", @"Windows-1257": @"windows-1257",
            @"Windows-1258": @"windows-1258", @"Windows 949": @"windows-949",
            @"KOI8-R": @"koi8-r", @"KOI8-U": @"koi8-u",
            @"Macintosh": @"macintosh", @"Mac Roman": @"macintosh",
            @"Big5 (Traditional)": @"big5", @"Big5": @"big5",
            @"GB2312 (Simplified)": @"gb2312", @"GB2312": @"gb2312",
            @"GBK": @"gbk", @"Shift-JIS": @"shift_jis", @"EUC-KR": @"euc-kr",
            @"TIS-620": @"tis-620",
            @"OEM 720": @"windows-1256", @"OEM 737": @"ibm737", @"OEM 775": @"ibm775",
            @"OEM 850": @"ibm850", @"OEM 852": @"ibm852", @"OEM 855": @"ibm855",
            @"OEM 857": @"ibm857", @"OEM 858": @"ibm850", @"OEM 860": @"ibm860",
            @"OEM 861": @"ibm861", @"OEM 862": @"ibm862", @"OEM 863": @"ibm863",
            @"OEM 865": @"ibm865", @"OEM 866": @"ibm866", @"OEM 869": @"ibm869",
            @"OEM-US : CP437": @"cp437",
        };
    });
    if ([name isEqualToString:@"UTF-8"] || [name isEqualToString:@"UTF-8-BOM"]) return NSUTF8StringEncoding;
    if ([name hasPrefix:@"UTF-16 LE"]) return NSUTF16LittleEndianStringEncoding;
    if ([name hasPrefix:@"UTF-16 BE"]) return NSUTF16BigEndianStringEncoding;
    NSString *iana = ianaMap[name];
    if (!iana.length) return 0;
    CFStringEncoding cfEnc = CFStringConvertIANACharSetNameToEncoding((__bridge CFStringRef)iana);
    if (cfEnc == kCFStringEncodingInvalidId) return 0;
    return CFStringConvertEncodingToNSStringEncoding(cfEnc);
}

- (NSString *)decodeData:(NSData *)data intoString:(NSString **)outString detectedEncoding:(NSString **)outEncoding hasBOM:(BOOL *)outBom {
    if (outString) *outString = @"";
    if (outEncoding) *outEncoding = @"UTF-8";
    if (outBom) *outBom = NO;
    if (!data) return nil;
    const unsigned char *bytes = (const unsigned char *)data.bytes;
    NSUInteger len = data.length;

    BOOL utf8BOM = (len >= 3 && bytes[0] == 0xEF && bytes[1] == 0xBB && bytes[2] == 0xBF);
    BOOL utf16LEBOM = (len >= 2 && bytes[0] == 0xFF && bytes[1] == 0xFE);
    BOOL utf16BEBOM = (len >= 2 && bytes[0] == 0xFE && bytes[1] == 0xFF);

    if (utf8BOM) {
        NSData *payload = [data subdataWithRange:NSMakeRange(3, len - 3)];
        NSString *s = [[NSString alloc] initWithData:payload encoding:NSUTF8StringEncoding];
        if (!s) s = [[NSString alloc] initWithData:payload encoding:NSISOLatin1StringEncoding] ?: @"";
        if (outString) *outString = s;
        if (outEncoding) *outEncoding = @"UTF-8-BOM";
        if (outBom) *outBom = YES;
        return @"UTF-8-BOM";
    }
    if (utf16LEBOM || utf16BEBOM) {
        NSData *payload = [data subdataWithRange:NSMakeRange(2, len - 2)];
        NSStringEncoding enc = utf16LEBOM ? NSUTF16LittleEndianStringEncoding : NSUTF16BigEndianStringEncoding;
        NSString *s = [[NSString alloc] initWithData:payload encoding:enc];
        if (!s) s = @"";
        if (outString) *outString = s;
        if (outEncoding) *outEncoding = utf16LEBOM ? @"UTF-16 LE BOM" : @"UTF-16 BE BOM";
        if (outBom) *outBom = YES;
        return utf16LEBOM ? @"UTF-16 LE BOM" : @"UTF-16 BE BOM";
    }
    // Heuristic for UTF-16 without BOM: many NUL bytes on one parity.
    if (len >= 4 && len % 2 == 0) {
        NSUInteger sample = MIN(len, (NSUInteger)2048);
        NSUInteger evenNul = 0, oddNul = 0;
        for (NSUInteger i = 0; i + 1 < sample; i += 2) {
            if (bytes[i] == 0) evenNul++;
            if (bytes[i + 1] == 0) oddNul++;
        }
        NSUInteger pairs = sample / 2;
        if (pairs > 0 && oddNul > pairs * 0.4 && evenNul < pairs * 0.05) {
            NSString *s = [[NSString alloc] initWithData:data encoding:NSUTF16LittleEndianStringEncoding];
            if (s) {
                if (outString) *outString = s;
                if (outEncoding) *outEncoding = @"UTF-16 LE";
                if (outBom) *outBom = NO;
                return @"UTF-16 LE";
            }
        } else if (pairs > 0 && evenNul > pairs * 0.4 && oddNul < pairs * 0.05) {
            NSString *s = [[NSString alloc] initWithData:data encoding:NSUTF16BigEndianStringEncoding];
            if (s) {
                if (outString) *outString = s;
                if (outEncoding) *outEncoding = @"UTF-16 BE";
                if (outBom) *outBom = NO;
                return @"UTF-16 BE";
            }
        }
    }
    // Try UTF-8.
    if (len == 0) {
        if (outString) *outString = @"";
        if (outEncoding) *outEncoding = @"UTF-8";
        return @"UTF-8";
    }
    NSString *utf8 = [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding];
    if (utf8) {
        if (outString) *outString = utf8;
        if (outEncoding) *outEncoding = @"UTF-8";
        if (outBom) *outBom = NO;
        return @"UTF-8";
    }
    // Fall back to Windows-1252 ("ANSI" in Notepad++ parlance).
    NSString *ansi = [[NSString alloc] initWithData:data encoding:NSWindowsCP1252StringEncoding];
    if (!ansi) ansi = [[NSString alloc] initWithData:data encoding:NSISOLatin1StringEncoding] ?: @"";
    if (outString) *outString = ansi;
    if (outEncoding) *outEncoding = @"ANSI";
    if (outBom) *outBom = NO;
    return @"ANSI";
}

- (NSData *)encodeString:(NSString *)string encodingName:(NSString *)encodingName includeBOM:(BOOL)includeBOM {
    if (!string) return [NSData data];
    NSString *enc = encodingName.length ? encodingName : @"UTF-8";
    NSStringEncoding nsEnc = nsEncodingForName(enc);
    if (nsEnc == 0) nsEnc = NSUTF8StringEncoding;
    NSData *body = [string dataUsingEncoding:nsEnc allowLossyConversion:YES];
    if (!body) body = [string dataUsingEncoding:NSUTF8StringEncoding allowLossyConversion:YES] ?: [NSData data];
    BOOL addBOM = includeBOM || [enc isEqualToString:@"UTF-8-BOM"] || [enc containsString:@"BOM"];
    if ([enc isEqualToString:@"UTF-8"] || [enc isEqualToString:@"UTF-8-BOM"]) {
        if (addBOM) {
            NSMutableData *d = [NSMutableData dataWithBytes:"\xEF\xBB\xBF" length:3];
            [d appendData:body];
            return d;
        }
        return body;
    }
    if ([enc hasPrefix:@"UTF-16 LE"]) {
        if (addBOM) {
            NSMutableData *d = [NSMutableData dataWithBytes:"\xFF\xFE" length:2];
            [d appendData:body];
            return d;
        }
        return body;
    }
    if ([enc hasPrefix:@"UTF-16 BE"]) {
        if (addBOM) {
            NSMutableData *d = [NSMutableData dataWithBytes:"\xFE\xFF" length:2];
            [d appendData:body];
            return d;
        }
        return body;
    }
    return body;
}

#pragma mark Preferences

- (NSString *)defaultFontName { return [[NSUserDefaults standardUserDefaults] stringForKey:@"DefaultFontName"] ?: @"Menlo"; }
- (void)setDefaultFontName:(NSString *)v { [[NSUserDefaults standardUserDefaults] setObject:v forKey:@"DefaultFontName"]; }
- (NSInteger)defaultFontSize { NSInteger v = [[NSUserDefaults standardUserDefaults] integerForKey:@"DefaultFontSize"]; return v > 0 ? v : 13; }
- (void)setDefaultFontSize:(NSInteger)v { [[NSUserDefaults standardUserDefaults] setInteger:v forKey:@"DefaultFontSize"]; }
- (NSString *)themeName { return [[NSUserDefaults standardUserDefaults] stringForKey:@"ThemeName"] ?: @"Default"; }
- (void)setThemeName:(NSString *)v { [[NSUserDefaults standardUserDefaults] setObject:(v ?: @"Default") forKey:@"ThemeName"]; }
- (NSString *)defaultLanguageName { return [[NSUserDefaults standardUserDefaults] stringForKey:@"DefaultLanguageName"] ?: @"normal"; }
- (void)setDefaultLanguageName:(NSString *)v { [[NSUserDefaults standardUserDefaults] setObject:(v ?: @"normal") forKey:@"DefaultLanguageName"]; }
- (BOOL)wordWrap { return [[NSUserDefaults standardUserDefaults] boolForKey:@"WordWrap"]; }
- (void)setWordWrap:(BOOL)v { [[NSUserDefaults standardUserDefaults] setBool:v forKey:@"WordWrap"]; }
- (BOOL)showLineNumbers { return [[NSUserDefaults standardUserDefaults] boolForKey:@"ShowLineNumbers"]; }
- (void)setShowLineNumbers:(BOOL)v { [[NSUserDefaults standardUserDefaults] setBool:v forKey:@"ShowLineNumbers"]; }
- (BOOL)showSymbolMargin { return [[NSUserDefaults standardUserDefaults] boolForKey:@"ShowSymbolMargin"]; }
- (void)setShowSymbolMargin:(BOOL)v { [[NSUserDefaults standardUserDefaults] setBool:v forKey:@"ShowSymbolMargin"]; }
- (BOOL)showWhitespace { return [[NSUserDefaults standardUserDefaults] boolForKey:@"ShowWhitespace"]; }
- (void)setShowWhitespace:(BOOL)v { [[NSUserDefaults standardUserDefaults] setBool:v forKey:@"ShowWhitespace"]; }
- (BOOL)showEOL { return [[NSUserDefaults standardUserDefaults] boolForKey:@"ShowEOL"]; }
- (void)setShowEOL:(BOOL)v { [[NSUserDefaults standardUserDefaults] setBool:v forKey:@"ShowEOL"]; }
- (BOOL)autoCompleteEnabled { return [[NSUserDefaults standardUserDefaults] boolForKey:@"AutoCompleteEnabled"]; }
- (void)setAutoCompleteEnabled:(BOOL)v { [[NSUserDefaults standardUserDefaults] setBool:v forKey:@"AutoCompleteEnabled"]; }
- (BOOL)autoCloseBrackets { return [[NSUserDefaults standardUserDefaults] boolForKey:@"AutoCloseBrackets"]; }
- (void)setAutoCloseBrackets:(BOOL)v { [[NSUserDefaults standardUserDefaults] setBool:v forKey:@"AutoCloseBrackets"]; }
- (BOOL)smartHighlighting { return [[NSUserDefaults standardUserDefaults] boolForKey:@"SmartHighlighting"]; }
- (void)setSmartHighlighting:(BOOL)v { [[NSUserDefaults standardUserDefaults] setBool:v forKey:@"SmartHighlighting"]; }
- (BOOL)rememberSession { return [[NSUserDefaults standardUserDefaults] boolForKey:@"RememberSession"]; }
- (void)setRememberSession:(BOOL)v { [[NSUserDefaults standardUserDefaults] setBool:v forKey:@"RememberSession"]; }
- (BOOL)backupOnSave { return [[NSUserDefaults standardUserDefaults] boolForKey:@"BackupOnSave"]; }
- (void)setBackupOnSave:(BOOL)v { [[NSUserDefaults standardUserDefaults] setBool:v forKey:@"BackupOnSave"]; }
- (BOOL)alwaysOnTop { return [[NSUserDefaults standardUserDefaults] boolForKey:@"AlwaysOnTop"]; }
- (void)setAlwaysOnTop:(BOOL)v { [[NSUserDefaults standardUserDefaults] setBool:v forKey:@"AlwaysOnTop"]; }
- (BOOL)smoothFont { return [[NSUserDefaults standardUserDefaults] boolForKey:@"SmoothFont"]; }
- (void)setSmoothFont:(BOOL)v { [[NSUserDefaults standardUserDefaults] setBool:v forKey:@"SmoothFont"]; }
- (NSInteger)tabSize { NSInteger v = [[NSUserDefaults standardUserDefaults] integerForKey:@"TabSize"]; return v > 0 ? v : 4; }
- (void)setTabSize:(NSInteger)v { [[NSUserDefaults standardUserDefaults] setInteger:MAX(1, v) forKey:@"TabSize"]; }
- (BOOL)useSpacesInsteadOfTabs { return [[NSUserDefaults standardUserDefaults] boolForKey:@"UseSpacesInsteadOfTabs"]; }
- (void)setUseSpacesInsteadOfTabs:(BOOL)v { [[NSUserDefaults standardUserDefaults] setBool:v forKey:@"UseSpacesInsteadOfTabs"]; }
- (NSArray<NSString *> *)recentFiles { return [[NSUserDefaults standardUserDefaults] arrayForKey:@"RecentFiles"] ?: @[]; }
- (void)setRecentFiles:(NSArray<NSString *> *)v { [[NSUserDefaults standardUserDefaults] setObject:(v ?: @[]) forKey:@"RecentFiles"]; }
- (NSArray<NSString *> *)sessionFiles { return [[NSUserDefaults standardUserDefaults] arrayForKey:@"SessionFiles"] ?: @[]; }
- (void)setSessionFiles:(NSArray<NSString *> *)v { [[NSUserDefaults standardUserDefaults] setObject:(v ?: @[]) forKey:@"SessionFiles"]; }

- (void)addRecentFile:(NSString *)path {
    if (!path.length) return;
    NSMutableArray *r = [self.recentFiles mutableCopy];
    [r removeObject:path];
    [r insertObject:path atIndex:0];
    if (r.count > 20) [r removeObjectsInRange:NSMakeRange(20, r.count - 20)];
    self.recentFiles = r;
}

@end
