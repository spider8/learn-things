import AppKit

/// O que do caminho cabe na barra de ferramentas. O título fica inteiro o quanto der: sai primeiro o
/// contador ("8 de 10"), depois as seções, e só então ele encurta.
public enum PathFit: Equatable, Sendable {
    case whole, withoutCounter, titleOnly

    /// `limit` é a largura que o caminho pode ter, com a margem dele.
    public init(sections: [String], title: String, counter: String?, limit: CGFloat) {
        let body = NSFont.preferredFont(forTextStyle: .body)
        let small = NSFont.preferredFont(forTextStyle: .subheadline)
        // Depois de cada seção vêm dois espaços de 6 pt e a seta; a margem é de 6 pt de cada lado, e
        // sobram uns pontos para o arredondamento.
        let path = sections.reduce(Self.width(title, .systemFont(ofSize: body.pointSize, weight: .semibold)) + 16) {
            $0 + Self.width($1, body) + 20
        }
        let count = counter.map { Self.width($0, small) + 10 } ?? 0
        self = path + count <= limit ? .whole : path <= limit ? .withoutCounter : .titleOnly
    }

    private static func width(_ text: String, _ font: NSFont) -> CGFloat {
        (text as NSString).size(withAttributes: [.font: font]).width.rounded(.up)
    }
}
