import LearnCore
import SwiftUI

/// Uma conta do curso no painel da Visão geral: "Capítulos lidos, 3 de 12", com a barra.
public struct ProgressRow: View {
    @Environment(\.appLanguage) private var language
    @Environment(\.textScale) private var scale
    private let title: String
    private let done: Int
    private let total: Int

    public init(_ title: String, _ done: Int, of total: Int) {
        self.title = title
        self.done = done
        self.total = total
    }

    public var body: some View {
        let count = language.t("\(done) of \(total)", "\(done) de \(total)")
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(title).foregroundStyle(Theme.prose)
                Spacer()
                Text(count).foregroundStyle(Theme.secondary).monospacedDigit()
            }
            .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.45))
            ZeroSafeProgressBar(value: Double(done), total: Double(max(total, 1)), tint: Theme.pass)
                .accessibilityLabel(title)
                .accessibilityValue(count)
        }
    }
}
