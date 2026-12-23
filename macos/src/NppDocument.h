#import <Cocoa/Cocoa.h>

@class NppEditor;
@class NppLanguage;

NS_ASSUME_NONNULL_BEGIN

/// One open tab/document: owns an NppEditor plus Notepad++-style metadata.
@interface NppDocument : NSObject

@property (nonatomic, strong, readonly) NppEditor *editor;
@property (nonatomic, copy, nullable) NSString *filePath;
@property (nonatomic, copy) NSString *untitledName;      // e.g. "new 1"
@property (nonatomic, copy) NSString *encoding;          // canonical name, e.g. "UTF-8", "UTF-8-BOM", "ANSI"
@property (nonatomic) int eolMode;                       // SC_EOL_CRLF / SC_EOL_CR / SC_EOL_LF
@property (nonatomic, strong) NppLanguage *language;
@property (nonatomic) BOOL isModified;
@property (nonatomic) BOOL readOnly;
@property (nonatomic) BOOL isUntitled;
@property (nonatomic, copy, nullable) NSDate *fileModificationDate;
@property (nonatomic) NSInteger backspaceUnindents;

- (instancetype)initUntitledWithIndex:(NSInteger)index;

/// Loads a file, detecting encoding, EOL and language. Returns NO on failure.
- (BOOL)loadFromFile:(NSString *)path error:(NSError **)error;
- (BOOL)loadPath:(NSString *)path;
- (BOOL)savePath:(NSString *)path;

/// Saves with the document's current encoding and EOL mode.
- (BOOL)saveToFile:(NSString *)path error:(NSError **)error;
- (BOOL)save:(NSError **)error;

- (NSString *)displayTitle;     // filename or "new 1"
- (NSString *)windowTitle;      // full path or displayTitle
- (NSData *)currentData;
- (void)setText:(NSString *)text;
- (NSString *)text;
- (void)convertEOL:(int)eolMode;
- (void)setEncoding:(NSString *)encoding markModified:(BOOL)modified;
- (void)applyLanguageForFile;
- (void)applyDefaultLanguage;

@end

NS_ASSUME_NONNULL_END
