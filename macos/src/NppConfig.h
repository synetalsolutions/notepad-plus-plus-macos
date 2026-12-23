#import <Cocoa/Cocoa.h>

@class ScintillaView;

NS_ASSUME_NONNULL_BEGIN

/// One style as described by Notepad++'s stylers.model.xml / theme files.
@interface NppStyle : NSObject
@property (nonatomic) int styleID;
@property (nonatomic) BOOL hasFg;
@property (nonatomic) BOOL hasBg;
@property (nonatomic) int fgRGB;          // 0xRRGGBB
@property (nonatomic) int bgRGB;          // 0xRRGGBB
@property (nonatomic, copy, nullable) NSString *fontName;
@property (nonatomic) BOOL hasFontStyle;
@property (nonatomic) int fontStyle;      // 0 normal, 1 bold, 2 italic, 4 underline
@property (nonatomic) int fontSize;       // 0 = unspecified
@property (nonatomic) int keywordClass;   // -1 = none, else Scintilla keyword index
@property (nonatomic, copy, nullable) NSString *widgetName; // for global widget styles
- (int)fgColourScintilla;
- (int)bgColourScintilla;
+ (int)colourFromHex:(NSString *)hex;
+ (int)scintillaColourFromRGB:(int)rgb;
@end

@interface NppLexerStyles : NSObject
@property (nonatomic, copy) NSString *name;
@property (nonatomic, copy) NSString *desc;
@property (nonatomic, strong) NSMutableDictionary<NSNumber *, NppStyle *> *styles;
@end

/// A language from langs.model.xml merged with Notepad++'s internal language table.
@interface NppLanguage : NSObject
@property (nonatomic, copy) NSString *name;          // model name, e.g. "cpp", "javascript.js"
@property (nonatomic, copy) NSString *displayName;   // e.g. "C++"
@property (nonatomic, copy) NSString *longName;      // e.g. "C++ source file"
@property (nonatomic, copy) NSString *lexerName;     // Lexilla lexer name, e.g. "cpp"
@property (nonatomic, copy) NSArray<NSString *> *extensions;
@property (nonatomic, copy) NSString *commentLine;
@property (nonatomic, copy) NSString *commentStart;
@property (nonatomic, copy) NSString *commentEnd;
@property (nonatomic, strong) NSMutableDictionary<NSString *, NSString *> *keywords; // name -> words
@property (nonatomic, readonly) NSString *commentLineLabel;
- (NSString *)keywordListForClass:(int)index; // Scintilla keyword index -> words
@end

@interface NppApiParam : NSObject
@property (nonatomic, copy) NSString *name;
@end

@interface NppApiEntry : NSObject
@property (nonatomic, copy) NSString *name;
@property (nonatomic) BOOL isFunction;
@property (nonatomic, copy) NSString *retVal;
@property (nonatomic, strong) NSArray<NppApiParam *> *params;
@end

/// Central configuration: languages, styles, themes, APIs, preferences and encodings.
@interface NppConfig : NSObject

+ (instancetype)sharedConfig;

- (void)loadResources;

@property (nonatomic, readonly) NSArray<NppLanguage *> *languages;
@property (nonatomic, readonly) NSArray<NSString *> *themeNames;
@property (nonatomic, readonly) NSDictionary<NSString *, NppLexerStyles *> *lexerStyles; // default model
@property (nonatomic, readonly) NSDictionary<NSString *, NppStyle *> *globalWidgetStyles; // by widget name (default model)
@property (nonatomic, readonly) NSDictionary<NSString *, NppStyle *> *themeGlobalWidgetStyles;
@property (nonatomic, readonly) NSDictionary<NSString *, NppLexerStyles *> *themeLexerStyles;

- (BOOL)hasLexerNamed:(NSString *)name;
- (nullable NppLanguage *)languageNamed:(NSString *)name;
- (nullable NppLanguage *)languageForExtension:(NSString *)ext; // without dot
- (nullable NppLanguage *)languageForFileName:(NSString *)fileName;
- (NppLanguage *)normalLanguage; // "normal" (plain text)
- (NppLanguage *)languageForLexer:(NSString *)lexerName;

/// Styling.
- (void)applyLanguage:(NppLanguage *)language toView:(NSView *)view;
- (void)applyGlobalStylesToView:(NSView *)view;
- (NSDictionary<NSString *, NppStyle *> *)effectiveGlobalStyles; // widget name -> style, theme override merged over default
- (NppStyle *)globalStyleNamed:(NSString *)name;

/// Autocomplete API data.
- (NSArray<NppApiEntry *> *)apiEntriesForLanguage:(NppLanguage *)language;

/// User-defined languages (UDL) shipped with the app.
@property (nonatomic, readonly) NSArray<NSDictionary *> *userLanguages; // {name, ext, path}

/// Encodings.
- (NSArray<NSString *> *)encodingNames;
- (nullable NSString *)decodeData:(NSData *)data intoString:(NSString **)outString detectedEncoding:(NSString **)outEncoding hasBOM:(BOOL *)outBom;
- (nullable NSData *)encodeString:(NSString *)string encodingName:(NSString *)encodingName includeBOM:(BOOL)includeBOM;
- (NSString *)encodingWithBOM:(NSString *)encodingName bom:(BOOL)bom;
- (BOOL)encodingHasBOM:(NSString *)encodingName;

/// Preferences (NSUserDefaults backed).
@property (nonatomic, copy) NSString *defaultFontName;
@property (nonatomic) NSInteger defaultFontSize;
@property (nonatomic, copy) NSString *themeName;       // "Default" or theme file name
@property (nonatomic, copy) NSString *defaultLanguageName;
@property (nonatomic) BOOL wordWrap;
@property (nonatomic) BOOL showLineNumbers;
@property (nonatomic) BOOL showSymbolMargin;           // fold margin
@property (nonatomic) BOOL showWhitespace;
@property (nonatomic) BOOL showEOL;
@property (nonatomic) BOOL autoCompleteEnabled;
@property (nonatomic) BOOL autoCloseBrackets;
@property (nonatomic) BOOL smartHighlighting;
@property (nonatomic) BOOL rememberSession;
@property (nonatomic) BOOL backupOnSave;
@property (nonatomic) BOOL alwaysOnTop;
@property (nonatomic) BOOL smoothFont;
@property (nonatomic) NSInteger tabSize;
@property (nonatomic) BOOL useSpacesInsteadOfTabs;
@property (nonatomic, strong) NSArray<NSString *> *recentFiles;
@property (nonatomic, strong) NSArray<NSString *> *sessionFiles;

- (void)addRecentFile:(NSString *)path;
- (NSString *)resourcesPath;
- (NSString *)themesPath;

@end

NS_ASSUME_NONNULL_END
