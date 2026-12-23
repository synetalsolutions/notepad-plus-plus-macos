import SwiftUI

/// SwiftUI Find / Replace sheet.
struct FindReplaceView: View {
    @EnvironmentObject var model: AppModel
    @FocusState private var findFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Find / Replace")
                .font(.headline)

            HStack(spacing: 8) {
                Text("Find what:")
                    .frame(width: 92, alignment: .trailing)
                TextField("Search text or regular expression", text: $model.findState.find)
                    .textFieldStyle(.roundedBorder)
                    .focused($findFocused)
                    .onSubmit {
                        _ = model.selectNextMatch(forward: true)
                    }
            }

            HStack(spacing: 8) {
                Text("Replace with:")
                    .frame(width: 92, alignment: .trailing)
                TextField("Replacement text (regex supports \\1 back-references)", text: $model.findState.replace)
                    .textFieldStyle(.roundedBorder)
            }

            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 18) {
                    Toggle("Match case", isOn: $model.findState.matchCase)
                    Toggle("Match whole word", isOn: $model.findState.wholeWord)
                    Toggle("Regular expression", isOn: $model.findState.regex)
                }
                HStack(spacing: 18) {
                    Toggle("Wrap around", isOn: $model.findState.wrap)
                    Toggle("In selection", isOn: $model.findState.inSelection)
                    Toggle(". matches newline", isOn: $model.findState.dotAll)
                        .disabled(!model.findState.regex)
                }
            }
            .toggleStyle(.checkbox)
            .font(.system(size: 12))

            HStack(spacing: 8) {
                Button("Find Previous") { _ = model.selectNextMatch(forward: false) }
                Button("Find Next") { _ = model.selectNextMatch(forward: true) }
                    .keyboardShortcut(.defaultAction)
                Button("Count") { model.countMatchesAction() }
                Button("Mark All") { model.markAllMatchesAction() }
                Button("Clear Marks") { model.clearFindMarksAction() }
            }

            HStack(spacing: 8) {
                Button("Replace") { model.replaceAction() }
                Button("Replace All") { model.replaceAllAction() }
                Spacer()
                Button("Close") { model.showFindReplace = false }
                    .keyboardShortcut(.cancelAction)
            }

            if !model.findStatus.isEmpty {
                Text(model.findStatus)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(20)
        .frame(width: 660)
        .onAppear {
            findFocused = true
        }
    }
}
