import LearnCore
import AppKit
import SwiftUI

/// A button that copies `text` and says for two seconds that it copied.
public struct CopyButton: View {
    @Environment(\.appLanguage) private var lang
    @State private var copies = 0
    @State private var copied = false
    let title: String
    let text: String

    public init(_ title: String, text: String) {
        self.title = title
        self.text = text
    }

    public var body: some View {
        Button {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(text, forType: .string)
            copies += 1
            AccessibilityNotification.Announcement(lang.t("Copied", "Copiado")).post()
        } label: {
            Label(copied ? lang.t("Copied", "Copiado") : title, systemImage: copied ? "checkmark" : "doc.on.doc")
        }
        .task(id: copies) {
            guard copies > 0 else { return }
            copied = true
            try? await Task.sleep(for: .seconds(2))
            if !Task.isCancelled { copied = false }
        }
    }
}
