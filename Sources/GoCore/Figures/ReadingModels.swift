import LearnCore

/// Um texto lido por um `Read` de cada vez, com um balde de tamanho fixo e uma fonte que entrega aos pedaços.
package struct ReadWalk: Sendable, Equatable {
    package struct Step: Sendable, Equatable {
        /// De onde a leitura começou na fonte.
        package let start: Int
        package let count: Int
        /// O balde depois da leitura; nulo onde nunca caiu nada.
        package let bucket: [Character?]
        package let ended: Bool
    }

    package let text: String
    package let bucket: Int
    /// Quantos bytes chegam de cada vez.
    package let delivery: Int
    package let steps: [Step]

    package init(text: String, bucket: Int, delivery: Int) {
        self.text = text
        self.bucket = bucket
        self.delivery = delivery
        let all = Array(text)
        var steps: [Step] = [], content = [Character?](repeating: nil, count: bucket), at = 0, piece = 0
        while at < all.count {
            if piece == 0 { piece = min(delivery, all.count - at) }
            let n = min(bucket, piece)
            for i in 0..<n { content[i] = all[at + i] }
            steps.append(Step(start: at, count: n, bucket: content, ended: false))
            at += n
            piece -= n
        }
        steps.append(Step(start: at, count: 0, bucket: content, ended: true))
        self.steps = steps
    }

    /// O que o programa escreve depois de tantas leituras.
    package func output(after count: Int) -> String {
        let all = Array(text)
        return steps.prefix(count).map { "\($0.count) \"\(String(all[$0.start..<$0.start + $0.count]))\"" }.joined(separator: "\n")
    }

    package var program: CheckedProgram {
        CheckedProgram("""
            b := make([]byte, \(bucket))
            for {
            	n, err := r.Read(b)
            	fmt.Printf("%d %q\\n", n, b[:n])
            	if err == io.EOF {
            		break
            	}
            }
            """, setup: """
            type pieces struct {
            	text      string
            	size, now int
            }

            func (p *pieces) Read(b []byte) (int, error) {
            	if len(p.text) == 0 {
            		return 0, io.EOF
            	}
            	if p.now == 0 {
            		p.now = min(p.size, len(p.text))
            	}
            	n := copy(b, p.text[:p.now])
            	p.text = p.text[n:]
            	p.now -= n
            	return n, nil
            }

            r := &pieces{text: "\(text)", size: \(delivery)}
            """, output: output(after: steps.count))
    }

    package static func samples(_ lang: AppLanguage) -> [ReadWalk] {
        [(3, 7), (3, 2), (5, 3), (7, 7), (2, 4), (8, 2)].map { ReadWalk(text: lang.t("one two", "um dois"), bucket: $0.0, delivery: $0.1) }
    }
}

/// Um campo de struct e o que o `encoding/json` faz com ele.
package struct JSONField: Sendable, Equatable {
    package enum Form: CaseIterable, Sendable { case plain, tagged, hidden }

    package let name: String
    package let type: String
    package let value: String
    package let key: String
    package var form: Form

    package var declared: String {
        let name = form == .hidden ? self.name.lowercased() : self.name
        return "\(name) \(type)" + (form == .tagged ? " `json:\"\(key)\"`" : "")
    }

    /// A chave que sai no JSON; nula quando o campo não sai.
    package var written: String? {
        switch form {
        case .plain: name
        case .tagged: key
        case .hidden: nil
        }
    }

    package static func book(_ lang: AppLanguage, _ forms: [Form]) -> [JSONField] {
        let fields = lang == .en
            ? [("Title", "string", "\"Dune\"", "title"), ("Pages", "int", "412", "pages"), ("Read", "bool", "true", "was_read")]
            : [("Titulo", "string", "\"Duna\"", "titulo"), ("Paginas", "int", "412", "paginas"), ("Lido", "bool", "true", "ja_lido")]
        return zip(fields, forms).map { JSONField(name: $0.0, type: $0.1, value: $0.2, key: $0.3, form: $1) }
    }

    package static func json(_ fields: [JSONField]) -> String {
        "{" + fields.compactMap { field in field.written.map { "\"\($0)\":\(field.value)" } }.joined(separator: ",") + "}"
    }

    package static func program(_ fields: [JSONField], _ lang: AppLanguage) -> CheckedProgram {
        let type = lang.t("Book", "Livro")
        return CheckedProgram("""
            b, err := json.Marshal(\(type){\(fields.map(\.value).joined(separator: ", "))})
            fmt.Println(string(b), err)
            """, setup: "type \(type) struct {\n" + fields.map { "\t\($0.declared)\n" }.joined() + "}\n", output: json(fields) + " <nil>")
    }

    package static func samples(_ lang: AppLanguage) -> [CheckedProgram] {
        [[.plain, .plain, .plain], [.tagged, .plain, .hidden], [.tagged, .tagged, .tagged], [.hidden, .hidden, .hidden]].map { (forms: [Form]) in program(book(lang, forms), lang) }
    }
}
