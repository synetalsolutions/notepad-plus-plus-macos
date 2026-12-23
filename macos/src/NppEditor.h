#import <Cocoa/Cocoa.h>

@class ScintillaView;
@class NppEditor;
@class NppDocument;
@class NppLanguage;

NS_ASSUME_NONNULL_BEGIN

/// Objective-C friendly scalar types (64-bit on macOS); only used for SwiftUI interop.
typedef long NppSptr;
typedef unsigned long NppUptr;

@protocol NppEditorDelegate <NSObject>
- (void)editorDidUpdateUI:(NppEditor *)editor updated:(int)updated;
- (void)editorDidModify:(NppEditor *)editor;
- (void)editor:(NppEditor *)editor savePointChanged:(BOOL)saved;
- (void)editor:(NppEditor *)editor charAdded:(int)ch;
- (void)editor:(NppEditor *)editor marginClicked:(int)margin position:(NSInteger)position modifiers:(int)modifiers;
- (void)editorZoomChanged:(NppEditor *)editor;
@end

/// Objective-C wrapper around a ScintillaView (Cocoa backend) with Notepad++ behaviour.
@interface NppEditor : NSObject

@property (nonatomic, strong, readonly) ScintillaView *view;
@property (nonatomic, weak) id<NppEditorDelegate> delegate;
@property (nonatomic, weak, nullable) NppDocument *document;
- (NSView *)nsView;

- (instancetype)initWithFrame:(NSRect)frame;

/// Raw Scintilla call.
- (long)msg:(unsigned int)message wParam:(unsigned long)wParam lParam:(long)lParam;

// Convenience text access.
- (NSString *)text;
- (NSString *)textInRange:(NSInteger)start length:(NSInteger)length;
- (void)setText:(NSString *)text;
- (NSInteger)textLength;
- (NSInteger)currentLine;      // 0-based
- (NSInteger)currentColumn;    // 0-based (character column)
- (NSInteger)caretPosition;
- (NSInteger)selectionLength;
- (NSInteger)lineCount;
- (NSInteger)zoom;
- (void)setZoom:(NSInteger)zoom;

// Setup / preferences.
- (void)setupScintilla;
- (void)applyPreferences;
- (void)applyGlobalStyles;
- (void)redoLanguageStyling;
- (void)updateLineNumberWidth;
- (void)updateSmartHighlight;
- (void)triggerAutocomplete;

// Navigation and editing helpers.
- (void)goToLine:(NSInteger)lineOneBased column:(NSInteger)columnOneBased;
- (void)toggleBookmark;
- (void)bookmarkNext:(BOOL)forward;
- (void)clearAllBookmarks;
- (void)scrollToCaret;
- (void)grabFocus;

// Macro recording/playback (replays SCN_MACRORECORD messages).
- (void)startMacroRecording;
- (void)stopMacroRecording;
- (BOOL)isRecordingMacro;
- (NSInteger)macroActionCount;
- (BOOL)playMacro;
- (void)playMacroRepeated:(NSInteger)count;
- (BOOL)saveMacroToPath:(NSString *)path;
- (BOOL)loadMacroFromPath:(NSString *)path;

@end

NS_ASSUME_NONNULL_END
