import ParsersCore
import LearnCore
import LearnUI
import SwiftUI

/// "my situation": each chip highlights in the comparison table the techniques that fit and changes
/// the note. Clicking the active chip again removes the filter.
struct TechniquePickDemo: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    let demo: GuideDemo
    @State private var selected: String?

    var body: some View {
        let picks = app.demos.techniquePicks
        let pick = selected.flatMap { picks.picks[$0] }
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 8) {
                LabelText(app.t("my situation", "minha situação"), tracking: 1)
                FlowLayout(spacing: 6) {
                    ForEach(demo.options ?? [], id: \.self) { option in
                        let key = option[0]
                        Button(option[1]) { selected = selected == key ? nil : key }
                            .buttonStyle(ChipStyle(selected: selected == key))
                            .accessibilityAddTraits(selected == key ? .isSelected : [])
                    }
                }
            }

            Text(pick?.note ?? picks.unfiltered)
                .font(Theme.scaled(14, scale: scale))
                .foregroundStyle(Theme.prose)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: Theme.measure * scale, minHeight: 40 * scale, alignment: .topLeading)

            if let table = demo.table {
                GuideTableView(table: table, highlighted: pick?.rows ?? [])
            }
        }
    }
}
