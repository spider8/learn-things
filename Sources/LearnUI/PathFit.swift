import AppKit

/// What of the path fits in the toolbar. The title stays whole as long as possible: the counter
/// goes first ("8 of 10"), then the sections, and only then does it shorten.
public enum PathFit: Equatable, Sendable {
    case whole, withoutCounter, titleOnly

    /// `limit` is the width the path may take, margin included.
    public init(sections: [String], title: String, counter: String?, limit: CGFloat) {
        let body = NSFont.preferredFont(forTextStyle: .body)
        let small = NSFont.preferredFont(forTextStyle: .subheadline)
        // After each section come two 6 pt spaces and the arrow; the margin is 6 pt on each side,
        // with a few points to spare for rounding.
        let path = sections.reduce(Self.width(title, .systemFont(ofSize: body.pointSize, weight: .semibold)) + 16) {
            $0 + Self.width($1, body) + 20
        }
        let count = counter.map { Self.width($0, small) + 10 } ?? 0
        self = path + count <= limit ? .whole : path <= limit ? .withoutCounter : .titleOnly
    }

    static func width(_ text: String, _ font: NSFont) -> CGFloat {
        (text as NSString).size(withAttributes: [.font: font]).width.rounded(.up)
    }
}
