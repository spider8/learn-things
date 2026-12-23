/// O que dizem em inglês os nomes e os textos do banco. O SQL é um só nos dois idiomas, com os nomes
/// em português: quem não lê português consulta o significado aqui, no Esquema.
public enum StoreGlossary {
    /// Um texto guardado numa coluna e o que ele diz em inglês.
    public struct Value: Hashable, Sendable {
        public let text: String
        public let meaning: String
    }

    public static func table(_ name: String) -> String? { tables[name] }
    public static func column(_ name: String) -> String? { columns[name] }

    /// Os textos em português de uma tabela da loja, por coluna, na ordem das colunas.
    public static func values(of table: String) -> [(column: String, values: [Value])] {
        (values[table] ?? []).map { column, pairs in (column, pairs.map { Value(text: $0, meaning: $1) }) }
    }

    private static let tables = [
        "avaliacoes": "reviews", "categorias": "categories", "clientes": "customers", "funcionarios": "employees",
        "itens_pedido": "order items", "pagamentos": "payments", "pedidos": "orders", "produtos": "products",
    ]

    private static let columns = [
        "adicionado_em": "added at", "admitido_em": "hired on", "agregado": "aggregate", "agregado_id": "aggregate id",
        "analista": "analyst", "ancestral_id": "ancestor id", "ano": "year", "ano_mes": "year and month", "antes": "before",
        "antigo": "old", "apelido": "nickname", "arquivado_em": "archived at", "assunto": "subject", "ate": "until",
        "ativo": "active", "atributo": "attribute", "atributos": "attributes", "atual": "current", "atualizado_em": "updated at",
        "autor": "author", "autor_id": "author id", "caminho": "path", "canal": "channel", "cargo": "job title",
        "categoria": "category", "categoria_id": "category id", "categoria_raiz": "root category",
        "chave_idempotencia": "idempotency key", "cidade": "city", "cli_id": "customer id", "cliente": "customer",
        "cliente_cidade": "customer's city", "cliente_email": "customer's email", "cliente_id": "customer id",
        "cliente_key": "customer key", "cliente_nome": "customer's name", "cliente_uf": "customer's state",
        "cnpj": "company tax id", "codigo": "code", "comentario": "comment", "comentavel_id": "commented item id",
        "comentavel_tipo": "commented item type", "confidencial": "confidential", "conjuge_id": "spouse id", "conta": "account",
        "conta_id": "account id", "cor": "color", "corpo": "body", "cpf": "personal tax id", "criado": "created",
        "criado_em": "created at", "cupom": "coupon", "data": "date", "data_key": "date key", "data_pedido": "order date",
        "data_txt": "date as text", "de": "from", "de_plantao": "on call", "departamento": "department", "depende_de": "depends on",
        "depois": "after", "descendente_id": "descendant id", "desconto": "discount", "desconto_pct": "discount (%)",
        "descricao": "description", "destino": "destination", "detalhe": "detail", "dia": "day", "dia_semana": "day of the week",
        "documento": "document", "em": "at", "emitida_em": "issued at", "escritas_disco": "disk writes",
        "escritas_usuario": "user writes", "estoque": "stock", "excluido_em": "deleted at", "faixa": "range",
        "faixa_preco": "price range", "feriado": "holiday", "fim": "end", "fim_de_semana": "weekend", "fornecedor": "supplier",
        "funcionario_id": "employee id", "gerente_id": "manager id", "idade": "age", "importado_em": "imported at",
        "indicacao": "referral", "indicado_por": "referred by", "inicio": "start", "jogador": "player", "lido_em": "read at",
        "limite": "limit", "linha": "row", "linhas": "rows", "local": "place", "loja": "store", "loja_id": "store id",
        "lote": "batch", "marca": "brand", "medico": "doctor", "mes": "month", "meta": "target", "metodo": "method",
        "metodo_pagamento": "payment method", "motivo": "reason", "n_comentarios": "number of comments", "nascimento": "birth date",
        "nivel": "level", "nome": "name", "nome_completo": "full name", "nome_dia": "day name", "nome_mes": "month name",
        "nota": "rating or grade", "novo": "new", "novo_preco": "new price", "numero": "number", "obs": "notes", "ocorrido": "occurred",
        "operacao": "operation", "origem": "origin", "paciente": "patient", "pacote": "package", "pagina": "page", "pago_em": "paid at",
        "pai_id": "parent id", "pais": "country", "papel": "role", "para": "to", "ped_id": "order id", "pedido_id": "order id",
        "pedidos": "orders", "pergunta": "question", "periodo": "period", "plano": "plan", "pontos": "points", "posicao": "position",
        "prazo": "deadline", "preco": "price", "preco_lista": "list price", "preco_tabela": "list price", "preco_txt": "price as text",
        "preco_unitario": "unit price", "primeiro_dia_mes": "first day of the month", "prioridade": "priority",
        "processado": "processed", "processado_em": "processed at", "prod_id": "product id", "produto": "product",
        "produto_id": "product id", "produto_key": "product key", "produto_nome": "product name", "profundidade": "depth",
        "projeto": "project", "qtd": "quantity", "qtd_estoque": "quantity in stock", "qtd_txt": "quantity as text", "quando": "when",
        "quantidade": "quantity", "razao_social": "company name", "receita": "revenue", "regiao": "region", "registrado": "recorded",
        "responsavel": "person in charge", "resposta": "answer", "sala": "room", "sala_id": "room id", "salario": "salary",
        "saldo": "balance", "segmento": "segment", "semana_iso": "ISO week", "servico": "service", "sessao_id": "session id",
        "tabela": "table", "telefone": "phone", "telefones": "phones", "texto": "text", "tipo": "type", "titular": "account holder",
        "titulo": "title", "transportadora": "carrier", "trimestre": "quarter", "uf": "state", "ultima": "last", "unidades": "units",
        "usuario": "user", "usuario_id": "user id", "valido": "valid", "valor": "amount or value", "valor_estoque": "stock value",
        "vence_em": "due on", "venda_id": "sale id", "vendas": "sales", "vendido_em": "sold at", "versao": "version",
        "vigencia": "validity period", "visitas": "visits", "visto": "seen", "voltagem": "voltage",
    ]

    private static let values: [String: [(String, KeyValuePairs<String, String>)]] = [
        "avaliacoes": [
            ("comentario", [
                "Excelente, recomendo!": "Excellent, I recommend it!", "Superou as expectativas.": "It exceeded my expectations.",
                "Perfeito.": "Perfect.", "Muito bom.": "Very good.", "Bom custo-benefício.": "Good value for money.",
                "Razoável.": "Fair.", "Cumpre o que promete.": "It does what it promises.", "Esperava mais.": "I expected more.",
                "Não recomendo.": "I don't recommend it.",
            ]),
        ],
        "categorias": [
            ("nome", [
                "Eletrônicos": "Electronics", "Computadores": "Computers", "Notebooks": "Laptops", "Periféricos": "Peripherals",
                "Celulares": "Cell phones", "Áudio": "Audio", "Casa": "Home", "Cozinha": "Kitchen", "Móveis": "Furniture",
                "Escritório": "Office", "Livros": "Books", "Tecnologia": "Technology", "Ficção": "Fiction", "Esportes": "Sports",
                "Ciclismo": "Cycling",
            ]),
        ],
        "funcionarios": [
            ("cargo", [
                "Gerente de Engenharia": "Engineering Manager", "Gerente de Dados": "Data Manager",
                "Gerente de Logística": "Logistics Manager", "Gerente de Atendimento": "Customer Service Manager",
                "Engenheiro Sênior": "Senior Engineer", "Engenheira Sênior": "Senior Engineer", "Engenheiro Pleno": "Mid-level Engineer",
                "Engenheira Pleno": "Mid-level Engineer", "Engenheiro Júnior": "Junior Engineer", "Engenheira de Dados": "Data Engineer",
                "Analista de Dados": "Data Analyst", "Analista de Logística": "Logistics Analyst", "Atendente": "Customer Service Agent",
                "Estagiário": "Intern",
            ]),
            ("departamento", ["Diretoria": "Executive Board", "Operações": "Operations", "Tecnologia": "Technology"]),
        ],
        "pagamentos": [
            ("metodo", ["boleto": "bank slip", "cartao": "card", "pix": "Pix, the Brazilian instant payment"]),
        ],
        "pedidos": [
            ("status", ["pendente": "pending", "pago": "paid", "enviado": "shipped", "entregue": "delivered", "cancelado": "canceled"]),
            ("cupom", ["BEMVINDO10": "WELCOME10", "FRETEGRATIS": "FREE SHIPPING"]),
        ],
        "produtos": [
            ("nome", [
                "Mouse sem fio": "Wireless mouse", "Teclado mecânico": "Mechanical keyboard", "Capa protetora": "Protective case",
                "Fone Bluetooth": "Bluetooth headphones", "Caixa de som portátil": "Portable speaker", "Fone com fio": "Wired headphones",
                "Cafeteira expresso": "Espresso machine", "Jogo de panelas": "Cookware set", "Liquidificador": "Blender",
                "Cadeira ergonômica": "Ergonomic chair", "Mesa regulável": "Adjustable desk", "Estante de livros": "Bookcase",
                "Sofá 3 lugares": "Three-seat sofa", "O Programador Pragmático": "The Pragmatic Programmer", "Duna": "Dune",
                "Fundação": "Foundation", "Bicicleta aro 29": "29-inch bicycle", "Capacete": "Helmet",
                "Garrafa térmica": "Insulated bottle", "Tapete de yoga": "Yoga mat",
            ]),
            ("atributos", [
                "ajuste_lombar": "lumbar adjustment", "armazenamento_gb": "storage in GB", "autor": "author",
                "cancelamento_ruido": "noise cancellation", "conexao": "connection", "cor": "color", "espessura_mm": "thickness in mm",
                "largura_cm": "width in cm", "litros": "liters", "marca": "brand", "marchas": "gears", "motorizada": "motorized",
                "paginas": "pages", "pecas": "pieces", "polegadas": "inches", "portas": "ports", "potencia_w": "power in W",
                "prateleiras": "shelves", "pressao_bar": "pressure in bar", "quadro": "frame", "resistente_agua": "water resistant",
                "tamanho": "size", "aluminio": "aluminum", "cinza": "gray", "inox": "stainless steel", "linho": "linen",
                "marrom": "brown", "prata": "silver", "preta": "black",
            ]),
            ("tags", [
                "acessorio": "accessory", "banco-de-dados": "database", "casa": "home", "classico": "classic",
                "custo-beneficio": "good value", "esporte": "sport", "leitura": "reading", "leve": "light", "livro": "book",
                "trabalho": "work", "viagem": "travel",
            ]),
        ],
    ]
}
