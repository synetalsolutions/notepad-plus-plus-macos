import SwiftUI

/// Edit and Search menu commands.
struct EditSearchCommands: Commands {
    @ObservedObject var model: AppModel

    private func functionKey(_ code: Int) -> KeyEquivalent {
        let scalar = UnicodeScalar(code) ?? UnicodeScalar(0x71)!
        return KeyEquivalent(Character(scalar))
    }

    var body: some Commands {
        CommandGroup(replacing: .undoRedo) {
            Button("Undo") { model.undoAction() }
                .keyboardShortcut("z", modifiers: .command)
            Button("Redo") { model.redoAction() }
                .keyboardShortcut("z", modifiers: [.command, .shift])
        }
        CommandGroup(replacing: .pasteboard) {
            Button("Cut") { model.cutAction() }
                .keyboardShortcut("x", modifiers: .command)
            Button("Copy") { model.copyAction() }
                .keyboardShortcut("c", modifiers: .command)
            Button("Paste") { model.pasteAction() }
                .keyboardShortcut("v", modifiers: .command)
            Button("Delete") { model.deleteSelectionAction() }
            Divider()
            Button("Select All") { model.selectAllAction() }
                .keyboardShortcut("a", modifiers: .command)
        }
        CommandGroup(after: .pasteboard) {
            Divider()
            Button("Duplicate Current Line") { model.duplicateLineAction() }
                .keyboardShortcut("d", modifiers: .command)
            Button("Delete Current Line") { model.deleteCurrentLineAction() }
                .keyboardShortcut("l", modifiers: .command)
            Button("Transpose Line") { model.transposeLineAction() }
                .keyboardShortcut("t", modifiers: .command)
            Button("Join Lines") { model.joinLinesAction() }
                .keyboardShortcut("j", modifiers: .command)
            Button("Move Line Up") { model.moveLineUpAction() }
                .keyboardShortcut(.upArrow, modifiers: [.command, .shift])
            Button("Move Line Down") { model.moveLineDownAction() }
                .keyboardShortcut(.downArrow, modifiers: [.command, .shift])
            Button("Increase Indent") { model.indentSelectionAction() }
                .keyboardShortcut("]", modifiers: .command)
            Button("Decrease Indent") { model.unindentSelectionAction() }
                .keyboardShortcut("[", modifiers: .command)
            Button("Column Editor...") { model.columnEditorAction() }
                .keyboardShortcut("c", modifiers: [.command, .option])

            Menu("Comment/Uncomment") {
                Button("Single Line Comment/Uncomment") { model.toggleSingleLineCommentAction() }
                    .keyboardShortcut("k", modifiers: .command)
                Button("Block Comment/Uncomment") { model.toggleBlockCommentAction() }
                    .keyboardShortcut("k", modifiers: [.command, .shift])
            }
            Menu("Convert Case") {
                Button("UPPERCASE") { model.toUpperCaseAction() }
                    .keyboardShortcut("u", modifiers: [.command, .shift])
                Button("lowercase") { model.toLowerCaseAction() }
                    .keyboardShortcut("u", modifiers: .command)
                Button("Proper Case") { model.properCaseAction() }
                Button("Sentence case") { model.sentenceCaseAction() }
                Button("Invert Case") { model.invertCaseAction() }
            }
            Menu("Line Operations") {
                Button("Trim Trailing Space") { model.trimTrailingSpaceAction() }
                Button("Trim Leading Space") { model.trimLeadingSpaceAction() }
                Button("Trim Leading and Trailing Space") { model.trimBothSpaceAction() }
                Divider()
                Button("Remove Empty Lines") { model.removeEmptyLinesAction() }
                Button("Remove Duplicate Lines") { model.removeDuplicateLinesAction() }
                Divider()
                Button("Sort Lines Ascending") { model.sortLinesAscendingAction() }
                Button("Sort Lines Descending") { model.sortLinesDescendingAction() }
            }
            Menu("EOL Conversion") {
                Button("Windows (CR LF)") { model.convertEOLWindowsAction() }
                Button("Unix (LF)") { model.convertEOLUnixAction() }
                Button("Macintosh (CR)") { model.convertEOLMacAction() }
            }
            Divider()
            Button("Insert Date/Time (short)") { model.insertDateTimeShortAction() }
            Button("Insert Date/Time (long)") { model.insertDateTimeLongAction() }
            Divider()
            Button("Overwrite Mode") { model.toggleOverwriteAction() }
        }

        CommandMenu("Search") {
            Button("Find...") { model.showFindReplacePanel() }
                .keyboardShortcut("f", modifiers: .command)
            Button("Replace...") { model.showFindReplacePanel() }
                .keyboardShortcut("f", modifiers: [.command, .option])
            Button("Find in Files...") { model.showFindInFilesWindow() }
                .keyboardShortcut("f", modifiers: [.command, .shift])
            Divider()
            Button("Find Next") { model.findNextAction() }
                .keyboardShortcut(functionKey(NSF3FunctionKey), modifiers: [])
            Button("Find Previous") { model.findPreviousAction() }
                .keyboardShortcut(functionKey(NSF3FunctionKey), modifiers: [.shift])
            Divider()
            Button("Go to Line...") { model.goToLineAction() }
                .keyboardShortcut("g", modifiers: .command)
            Button("Go to Matching Brace") { model.gotoMatchingBraceAction() }
                .keyboardShortcut("b", modifiers: .command)
            Divider()
            Menu("Bookmarks") {
                Button("Toggle Bookmark") { model.toggleBookmarkAction() }
                    .keyboardShortcut(functionKey(NSF2FunctionKey), modifiers: [.command])
                Button("Next Bookmark") { model.nextBookmarkAction() }
                    .keyboardShortcut(functionKey(NSF2FunctionKey), modifiers: [])
                Button("Previous Bookmark") { model.previousBookmarkAction() }
                    .keyboardShortcut(functionKey(NSF2FunctionKey), modifiers: [.shift])
                Button("Clear All Bookmarks") { model.clearAllBookmarksAction() }
            }
            Button("Clear Find Marks") { model.clearFindMarksAction() }
        }
    }
}
