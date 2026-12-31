/// What the database texts say in English. There is a single SQL for both languages, with names in
/// English and data in Portuguese: those who don't read Portuguese look up the meaning here, in the
/// Schema.
public enum StoreGlossary {
    /// A text stored in a column and what it says in English.
    public struct Value: Hashable, Sendable {
        public let text: String
        public let meaning: String
    }

    /// The Portuguese texts of a store table, by column, in column order.
    public static func values(of table: String) -> [(column: String, values: [Value])] {
        (values[table] ?? []).map { column, pairs in (column, pairs.map { Value(text: $0, meaning: $1) }) }
    }

    private static let values: [String: [(String, KeyValuePairs<String, String>)]] = [
        "reviews": [
            ("comment", [
                "Excelente, recomendo!": "Excellent, I recommend it!", "Superou as expectativas.": "It exceeded my expectations.",
                "Perfeito.": "Perfect.", "Muito bom.": "Very good.", "Bom custo-benefício.": "Good value for money.",
                "Razoável.": "Fair.", "Cumpre o que promete.": "It does what it promises.", "Esperava mais.": "I expected more.",
                "Não recomendo.": "I don't recommend it.",
            ]),
        ],
        "categories": [
            ("name", [
                "Eletrônicos": "Electronics", "Computadores": "Computers", "Notebooks": "Laptops", "Periféricos": "Peripherals",
                "Celulares": "Cell phones", "Áudio": "Audio", "Casa": "Home", "Cozinha": "Kitchen", "Móveis": "Furniture",
                "Escritório": "Office", "Livros": "Books", "Tecnologia": "Technology", "Ficção": "Fiction", "Esportes": "Sports",
                "Ciclismo": "Cycling",
            ]),
        ],
        "employees": [
            ("job_title", [
                "Gerente de Engenharia": "Engineering Manager", "Gerente de Dados": "Data Manager",
                "Gerente de Logística": "Logistics Manager", "Gerente de Atendimento": "Customer Service Manager",
                "Engenheiro Sênior": "Senior Engineer", "Engenheira Sênior": "Senior Engineer", "Engenheiro Pleno": "Mid-level Engineer",
                "Engenheira Pleno": "Mid-level Engineer", "Engenheiro Júnior": "Junior Engineer", "Engenheira de Dados": "Data Engineer",
                "Analista de Dados": "Data Analyst", "Analista de Logística": "Logistics Analyst", "Atendente": "Customer Service Agent",
                "Estagiário": "Intern",
            ]),
            ("department", ["Diretoria": "Executive Board", "Operações": "Operations", "Tecnologia": "Technology"]),
        ],
        "payments": [
            ("method", ["boleto": "bank slip", "cartao": "card", "pix": "Pix, the Brazilian instant payment"]),
        ],
        "orders": [
            ("status", ["pendente": "pending", "pago": "paid", "enviado": "shipped", "entregue": "delivered", "cancelado": "canceled"]),
            ("coupon", ["BEMVINDO10": "WELCOME10", "FRETEGRATIS": "FREE SHIPPING"]),
        ],
        "products": [
            ("name", [
                "Mouse sem fio": "Wireless mouse", "Teclado mecânico": "Mechanical keyboard", "Capa protetora": "Protective case",
                "Fone Bluetooth": "Bluetooth headphones", "Caixa de som portátil": "Portable speaker", "Fone com fio": "Wired headphones",
                "Cafeteira expresso": "Espresso machine", "Jogo de panelas": "Cookware set", "Liquidificador": "Blender",
                "Cadeira ergonômica": "Ergonomic chair", "Mesa regulável": "Adjustable desk", "Estante de livros": "Bookcase",
                "Sofá 3 lugares": "Three-seat sofa", "O Programador Pragmático": "The Pragmatic Programmer", "Duna": "Dune",
                "Fundação": "Foundation", "Bicicleta aro 29": "29-inch bicycle", "Capacete": "Helmet",
                "Garrafa térmica": "Insulated bottle", "Tapete de yoga": "Yoga mat",
            ]),
            ("attributes", [
                "aluminio": "aluminum", "cinza": "gray", "inox": "stainless steel", "linho": "linen", "marrom": "brown",
                "prata": "silver", "preta": "black",
            ]),
            ("tags", [
                "acessorio": "accessory", "banco-de-dados": "database", "casa": "home", "classico": "classic",
                "custo-beneficio": "good value", "esporte": "sport", "leitura": "reading", "leve": "light", "livro": "book",
                "trabalho": "work", "viagem": "travel",
            ]),
        ],
    ]
}
