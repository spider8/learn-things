import Foundation
import LearnCore

/// Um arquivo aberto no Rascunho (`main.rs`, um módulo extra ou `Cargo.toml`).
public struct PlaygroundFile: Identifiable, Codable, Hashable, Sendable {
    public var name: String
    public var content: String

    public var id: String { name }

    public init(name: String, content: String) {
        self.name = name
        self.content = content
    }
}

/// Como o Rascunho compila e executa o projeto atual.
public enum PlaygroundEngine: String, Codable, CaseIterable, Sendable {
    case rustc
    case cargo

    public func label(_ language: AppLanguage) -> String {
        switch self {
        case .rustc: "rustc"
        case .cargo: "Cargo"
        }
    }
}

/// Perfil de compilação: depuração (rápido, detecta estouros) ou otimizado (medições reais).
public enum BuildProfile: String, Codable, CaseIterable, Sendable {
    case debug
    case release

    public func label(_ language: AppLanguage) -> String {
        switch self {
        case .debug: language.t("Debug", "Depuração")
        case .release: "Release"
        }
    }
}

/// Estado completo do Rascunho: arquivos, aba ativa, entrada padrão, motor e perfil.
public struct PlaygroundWorkspace: Codable, Hashable, Sendable {
    public var files: [PlaygroundFile]
    public var activeFile: String
    public var stdin: String
    public var engine: PlaygroundEngine
    public var profile: BuildProfile

    public init(
        files: [PlaygroundFile],
        activeFile: String = "main.rs",
        stdin: String = "",
        engine: PlaygroundEngine = .rustc,
        profile: BuildProfile = .debug
    ) {
        self.files = files
        self.activeFile = files.contains { $0.name == activeFile } ? activeFile : (files.first?.name ?? "main.rs")
        self.stdin = stdin
        self.engine = engine
        self.profile = profile
    }

    public static func single(
        _ code: String,
        stdin: String = "",
        engine: PlaygroundEngine = .rustc,
        profile: BuildProfile = .debug
    ) -> PlaygroundWorkspace {
        var files = [PlaygroundFile(name: "main.rs", content: code)]
        if engine == .cargo {
            files.append(PlaygroundFile(name: "Cargo.toml", content: defaultCargoToml))
        }
        return PlaygroundWorkspace(files: files, activeFile: "main.rs", stdin: stdin, engine: engine, profile: profile)
    }

    public static let defaultCargoToml = """
    [package]
    name = "playground"
    version = "0.1.0"
    edition = "\(RustToolchain.edition)"

    [dependencies]

    """

    public var mainCode: String {
        files.first { $0.name == "main.rs" }?.content ?? files.first?.content ?? ""
    }

    public var activeCode: String {
        get { files.first { $0.name == activeFile }?.content ?? mainCode }
        set {
            if let i = files.firstIndex(where: { $0.name == activeFile }) {
                files[i].content = newValue
            }
        }
    }

    public var cargoToml: String {
        files.first { $0.name == "Cargo.toml" }?.content ?? Self.defaultCargoToml
    }

    /// Garante a presença de `Cargo.toml` quando o motor é Cargo.
    public mutating func ensureCargoManifest() {
        if !files.contains(where: { $0.name == "Cargo.toml" }) {
            files.append(PlaygroundFile(name: "Cargo.toml", content: Self.defaultCargoToml))
        }
    }

    /// Verdadeiro se `Cargo.toml` declarar alguma crate sob `[dependencies]` ou tabelas afins.
    public var hasExternalDependencies: Bool {
        var inDeps = false
        for raw in cargoToml.split(separator: "\n", omittingEmptySubsequences: false) {
            let line = raw.split(separator: "#", maxSplits: 1).first?.trimmingCharacters(in: .whitespaces) ?? ""
            if line.isEmpty { continue }
            if line.hasPrefix("[") {
                inDeps = line.contains("dependencies")
                continue
            }
            if inDeps, line.contains("=") { return true }
        }
        return false
    }

    /// Nome válido para um módulo `.rs` adicional no Rascunho (sem subpastas nem colisão).
    public static func sanitizeModuleFileName(_ raw: String) -> String? {
        var name = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if name.hasSuffix(".rs") { name = String(name.dropLast(3)) }
        guard !name.isEmpty,
              name != "main",
              name.wholeMatch(of: /[a-z_][a-z0-9_]*/) != nil else { return nil }
        return name + ".rs"
    }

    /// Escreve o projeto atual num diretório pronto para `cargo run` e `cargo test`.
    public func writeCargoProject(to directory: URL) throws {
        let fm = FileManager.default
        let src = directory.appendingPathComponent("src", isDirectory: true)
        try fm.createDirectory(at: src, withIntermediateDirectories: true)
        try cargoToml.write(to: directory.appendingPathComponent("Cargo.toml"), atomically: true, encoding: .utf8)
        for file in files where file.name != "Cargo.toml" {
            let safeName = URL(fileURLWithPath: file.name).lastPathComponent
            guard !safeName.isEmpty, safeName != ".", safeName != ".." else { continue }
            try file.content.write(to: src.appendingPathComponent(safeName), atomically: true, encoding: .utf8)
        }
    }
}

/// Um experimento interativo pronto para abrir no Rascunho.
public struct PlaygroundExperiment: Identifiable, Hashable, Sendable {
    public enum Category: String, CaseIterable, Identifiable, Sendable {
        case basics
        case memory
        case compare
        case cargo
        case projects

        public var id: String { rawValue }

        public func title(_ language: AppLanguage) -> String {
            switch self {
            case .basics: language.t("Basics & stdin", "Básicos e stdin")
            case .memory: language.t("Memory & allocation", "Memória e alocação")
            case .compare: language.t("Compare implementations", "Comparar implementações")
            case .cargo: language.t("Multi-file & Cargo", "Múltiplos arquivos e Cargo")
            case .projects: language.t("Practical projects", "Projetos práticos")
            }
        }

        public var symbol: String {
            switch self {
            case .basics: "play.rectangle"
            case .memory: "memorychip"
            case .compare: "gauge.with.dots.needle.67percent"
            case .cargo: "shippingbox"
            case .projects: "hammer"
            }
        }
    }

    public let id: String
    public let category: Category
    public let title: String
    public let summary: String
    public let workspace: PlaygroundWorkspace
    public let expectPanic: Bool

    public init(
        id: String,
        category: Category,
        title: String,
        summary: String,
        workspace: PlaygroundWorkspace,
        expectPanic: Bool = false
    ) {
        self.id = id
        self.category = category
        self.title = title
        self.summary = summary
        self.workspace = workspace
        self.expectPanic = expectPanic
    }

    public static func starter(_ language: AppLanguage) -> String {
        language == .pt ? """
        fn main() {
            let nome = "Ferris";
            let idade = 8;
            println!("Olá, {nome}! Você tem {idade} anos.");
        }

        """ : """
        fn main() {
            let name = "Ferris";
            let age = 8;
            println!("Hello, {name}! You are {age} years old.");
        }

        """
    }

    public static func library(_ language: AppLanguage) -> [PlaygroundExperiment] {
        language == .pt ? (portugueseLibrary + portugueseProjects) : (englishLibrary + englishProjects)
    }

    // MARK: - Biblioteca em português

    private static let portugueseLibrary: [PlaygroundExperiment] = [
        // Básicos e stdin
        PlaygroundExperiment(
            id: "hello",
            category: .basics,
            title: "Olá, mundo",
            summary: "Ponto de partida simples com variáveis e formatação.",
            workspace: .single(starter(.pt))
        ),
        PlaygroundExperiment(
            id: "stdin-lines",
            category: .basics,
            title: "Ler linhas do stdin",
            summary: "Lê linhas da aba Entrada (stdin), numera e resume o texto.",
            workspace: .single("""
            use std::io::{self, BufRead};

            fn main() {
                let mut linhas = 0usize;
                let mut palavras = 0usize;
                for (i, linha) in io::stdin().lock().lines().map_while(Result::ok).enumerate() {
                    let texto = linha.trim();
                    if texto.is_empty() {
                        continue;
                    }
                    linhas += 1;
                    palavras += texto.split_whitespace().count();
                    println!("{:>2}: {}", i + 1, texto);
                }
                println!("---");
                println!("Linhas úteis: {linhas} | Palavras: {palavras}");
            }

            """, stdin: "Ferris gosta de segurança\n\nRust verifica empréstimos antes de rodar\nTeste editar esta entrada\n")
        ),
        PlaygroundExperiment(
            id: "stdin-calc",
            category: .basics,
            title: "Calculadora via stdin",
            summary: "Interpreta operações linha a linha direto da entrada padrão.",
            workspace: .single("""
            use std::io::{self, BufRead};

            fn avaliar(linha: &str) -> Result<f64, String> {
                let partes: Vec<&str> = linha.split_whitespace().collect();
                if partes.len() != 3 {
                    return Err("use: <numero> <op> <numero>".into());
                }
                let a: f64 = partes[0].parse().map_err(|_| format!("número inválido: {}", partes[0]))?;
                let b: f64 = partes[2].parse().map_err(|_| format!("número inválido: {}", partes[2]))?;
                match partes[1] {
                    "+" => Ok(a + b),
                    "-" => Ok(a - b),
                    "*" => Ok(a * b),
                    "/" if b == 0.0 => Err("divisão por zero".into()),
                    "/" => Ok(a / b),
                    op => Err(format!("operador desconhecido: {op}")),
                }
            }

            fn main() {
                for linha in io::stdin().lock().lines().map_while(Result::ok) {
                    let limpa = linha.trim();
                    if limpa.is_empty() { continue; }
                    match avaliar(limpa) {
                        Ok(r) => println!("{limpa} = {r}"),
                        Err(e) => println!("{limpa} -> erro: {e}"),
                    }
                }
            }

            """, stdin: "12 + 30\n100 / 4\n7 * 6\n5 / 0\n")
        ),
        PlaygroundExperiment(
            id: "loop-value",
            category: .basics,
            title: "Laço com valor",
            summary: "Usa `break` para devolver o resultado de um `loop`.",
            workspace: .single("""
            fn main() {
                let mut n = 27u64;
                let mut passos = 0;
                let fim = loop {
                    if n == 1 {
                        break passos;
                    }
                    n = if n % 2 == 0 { n / 2 } else { 3 * n + 1 };
                    passos += 1;
                };
                println!("Collatz de 27 chega a 1 em {fim} passos");
            }

            """)
        ),
        PlaygroundExperiment(
            id: "move-borrow",
            category: .basics,
            title: "Mover e emprestar",
            summary: "Descomente a última linha para provocar o erro E0382.",
            workspace: .single("""
            fn tamanho(s: &String) -> usize {
                s.len()
            }

            fn main() {
                let a = String::from("ferrugem");
                let n = tamanho(&a); // empresta: a continua valendo
                let b = a;           // move: a deixa de valer
                println!("{b} tem {n} bytes");
                // println!("{a}"); // tire o comentário e leia o erro E0382
            }

            """)
        ),
        PlaygroundExperiment(
            id: "panic-runtime",
            category: .basics,
            title: "Pânico em tempo de execução",
            summary: "Mostra o diagnóstico de pânico ao acessar fora do vetor.",
            workspace: .single("""
            fn main() {
                let v = vec![10, 20, 30];
                let i = v.len();
                println!("o último é {}", v[i - 1]);
                println!("e depois dele vem {}", v[i]);
            }

            """),
            expectPanic: true
        ),

        // Memória e alocação
        PlaygroundExperiment(
            id: "type-sizes",
            category: .memory,
            title: "Tamanhos, alinhamento e nicho",
            summary: "Inspeciona `size_of`, `align_of` e otimização de nicho em `Option`.",
            workspace: .single("""
            use std::mem::{align_of, size_of};
            use std::num::NonZeroU32;

            fn mostrar<T>(nome: &str) {
                println!("{nome:<22} tamanho = {:>2} B | alinhamento = {:>2} B", size_of::<T>(), align_of::<T>());
            }

            fn main() {
                mostrar::<bool>("bool");
                mostrar::<char>("char");
                mostrar::<u32>("u32");
                mostrar::<Option<u32>>("Option<u32>");
                mostrar::<NonZeroU32>("NonZeroU32");
                mostrar::<Option<NonZeroU32>>("Option<NonZeroU32>");
                mostrar::<&u32>("&u32");
                mostrar::<Option<&u32>>("Option<&u32>");
                mostrar::<Box<u32>>("Box<u32>");
                mostrar::<Option<Box<u32>>>("Option<Box<u32>>");
                mostrar::<&str>("&str");
                mostrar::<String>("String");
                mostrar::<Vec<u8>>("Vec<u8>");
            }

            """)
        ),
        PlaygroundExperiment(
            id: "struct-layout",
            category: .memory,
            title: "Ordem dos campos e padding",
            summary: "Compara o layout padrão do Rust com `#[repr(C)]`.",
            workspace: .single("""
            use std::mem::size_of;

            #[allow(dead_code)]
            #[repr(C)]
            struct EspalhadaC { a: u8, b: u64, c: u8 }

            #[allow(dead_code)]
            #[repr(C)]
            struct AgrupadaC { b: u64, a: u8, c: u8 }

            #[allow(dead_code)]
            struct PadraoRust { a: u8, b: u64, c: u8 }

            fn main() {
                println!("repr(C) espalhada (u8, u64, u8): {} bytes", size_of::<EspalhadaC>());
                println!("repr(C) agrupada  (u64, u8, u8): {} bytes", size_of::<AgrupadaC>());
                println!("Layout padrão do Rust          : {} bytes", size_of::<PadraoRust>());
                println!();
                println!("No layout padrão o compilador pode reordenar campos para reduzir padding.");
            }

            """)
        ),
        PlaygroundExperiment(
            id: "vec-realloc",
            category: .memory,
            title: "Crescimento e realocações do Vec",
            summary: "Observa quando o endereço do heap muda ao inserir elementos.",
            workspace: .single("""
            fn acompanhar(nome: &str, mut v: Vec<i32>, total: usize) {
                let mut realocacoes = 0usize;
                let mut ultimo_ptr = v.as_ptr();
                let mut ultima_cap = v.capacity();
                for i in 0..total as i32 {
                    v.push(i);
                    if v.capacity() != ultima_cap {
                        let mudou_ptr = v.as_ptr() != ultimo_ptr;
                        if mudou_ptr { realocacoes += 1; }
                        println!("{nome:<16} len={:>2} cap={:>2} ptr={:p} {}", v.len(), v.capacity(), v.as_ptr(), if mudou_ptr { "(realocou)" } else { "" });
                        ultimo_ptr = v.as_ptr();
                        ultima_cap = v.capacity();
                    }
                }
                println!("=> {nome}: {realocacoes} mudanças de bloco no heap\\n");
            }

            fn main() {
                acompanhar("Vec::new()", Vec::new(), 33);
                acompanhar("with_capacity(33)", Vec::with_capacity(33), 33);
            }

            """)
        ),
        PlaygroundExperiment(
            id: "cow-borrow",
            category: .memory,
            title: "String, &str e Cow<str>",
            summary: "Evita alocar na heap quando o texto já está normalizado.",
            workspace: .single("""
            use std::borrow::Cow;

            fn limpar_espacos(texto: &str) -> Cow<'_, str> {
                if texto.contains("  ") {
                    let limpo = texto.split_whitespace().collect::<Vec<_>>().join(" ");
                    Cow::Owned(limpo)
                } else {
                    Cow::Borrowed(texto)
                }
            }

            fn main() {
                for entrada in ["Rust sem cópia", "Rust   com   espaços"] {
                    let res = limpar_espacos(entrada);
                    let modo = match &res {
                        Cow::Borrowed(_) => "emprestado (0 alocações)",
                        Cow::Owned(_) => "alocado (nova String)",
                    };
                    println!("{entrada:?} => {res:?} [{modo}]");
                }
            }

            """)
        ),
        PlaygroundExperiment(
            id: "smart-ptrs",
            category: .memory,
            title: "Box, Rc e Arc na memória",
            summary: "Compara tamanhos na pilha, ponteiros no heap e contagens.",
            workspace: .single("""
            use std::mem::size_of_val;
            use std::rc::Rc;
            use std::sync::Arc;

            fn main() {
                let b = Box::new([1u64; 8]);
                let rc1 = Rc::new(String::from("compartilhado"));
                let rc2 = Rc::clone(&rc1);
                let fraco = Rc::downgrade(&rc1);
                let arc1 = Arc::new(42i64);
                let arc2 = Arc::clone(&arc1);

                println!("Box<[u64; 8]>: pilha = {} B, dado no heap = {} B, ptr = {:p}", size_of_val(&b), size_of_val(&*b), &*b);
                println!("Rc<String>   : pilha = {} B, ptr1 == ptr2? {}, strong = {}, weak = {}",
                    size_of_val(&rc1), Rc::ptr_eq(&rc1, &rc2), Rc::strong_count(&rc1), Rc::weak_count(&rc1));
                println!("Weak ativo?  : {}", fraco.upgrade().is_some());
                println!("Arc<i64>     : pilha = {} B, ptr1 == ptr2? {}, strong = {}",
                    size_of_val(&arc1), Arc::ptr_eq(&arc1, &arc2), Arc::strong_count(&arc1));
            }

            """)
        ),

        // Comparar implementações
        PlaygroundExperiment(
            id: "cmp-capacity",
            category: .compare,
            title: "Vec::new vs capacidade inicial",
            summary: "Mede tempo e realocações ao inserir 200 mil números (alterne Depuração/Release).",
            workspace: .single("""
            use std::time::Instant;

            fn medir<F: FnOnce() -> Vec<usize>>(nome: &str, f: F) {
                let inicio = Instant::now();
                let v = f();
                let tempo = inicio.elapsed();
                println!("{nome:<22} len={} cap={} tempo={tempo:?}", v.len(), v.capacity());
            }

            fn main() {
                const N: usize = 200_000;
                medir("Vec::new()", || {
                    let mut v = Vec::new();
                    for i in 0..N { v.push(i); }
                    v
                });
                medir("Vec::with_capacity", || {
                    let mut v = Vec::with_capacity(N);
                    for i in 0..N { v.push(i); }
                    v
                });
            }

            """, profile: .release)
        ),
        PlaygroundExperiment(
            id: "cmp-lookup",
            category: .compare,
            title: "Busca: Vec vs HashSet vs BTreeSet",
            summary: "Compara 2.000 buscas em 10.000 itens entre estruturas da std.",
            workspace: .single("""
            use std::collections::{BTreeSet, HashSet};
            use std::time::Instant;

            fn main() {
                let dados: Vec<u32> = (0..10_000).collect();
                let hash: HashSet<u32> = dados.iter().copied().collect();
                let arvore: BTreeSet<u32> = dados.iter().copied().collect();
                let consultas: Vec<u32> = (0..2_000).map(|i| i * 7 % 12_000).collect();

                let t1 = Instant::now();
                let a = consultas.iter().filter(|x| dados.contains(x)).count();
                let d1 = t1.elapsed();

                let t2 = Instant::now();
                let b = consultas.iter().filter(|x| arvore.contains(x)).count();
                let d2 = t2.elapsed();

                let t3 = Instant::now();
                let c = consultas.iter().filter(|x| hash.contains(x)).count();
                let d3 = t3.elapsed();

                assert_eq!(a, b);
                assert_eq!(b, c);
                println!("Vec::contains      O(n)    : {d1:>10?} ({a} achados)");
                println!("BTreeSet::contains O(log n): {d2:>10?} ({b} achados)");
                println!("HashSet::contains  O(1)    : {d3:>10?} ({c} achados)");
            }

            """, profile: .release)
        ),
        PlaygroundExperiment(
            id: "cmp-iter-collect",
            category: .compare,
            title: "Iterador preguiçoso vs collect",
            summary: "Compara encadeamento sem alocar contra vetores intermediários.",
            workspace: .single("""
            use std::time::Instant;

            fn main() {
                let dados: Vec<u64> = (1..=300_000).collect();

                let t1 = Instant::now();
                let pares: Vec<u64> = dados.iter().copied().filter(|x| x % 2 == 0).collect();
                let quadrados: Vec<u64> = pares.iter().map(|x| x * x).collect();
                let soma1: u64 = quadrados.iter().sum();
                let d1 = t1.elapsed();

                let t2 = Instant::now();
                let soma2: u64 = dados.iter().copied().filter(|x| x % 2 == 0).map(|x| x * x).sum();
                let d2 = t2.elapsed();

                assert_eq!(soma1, soma2);
                println!("Com 2 collect() intermediários: {d1:>10?} (soma = {soma1})");
                println!("Iterador encadeado direto     : {d2:>10?} (soma = {soma2})");
            }

            """, profile: .release)
        ),
        PlaygroundExperiment(
            id: "cmp-string-build",
            category: .compare,
            title: "Montar texto: format! vs push_str",
            summary: "Compara custo de alocar em cada passo versus reutilizar um buffer.",
            workspace: .single("""
            use std::fmt::Write;
            use std::time::Instant;

            fn main() {
                const N: usize = 25_000;

                let t1 = Instant::now();
                let mut a = String::new();
                for i in 0..N {
                    a.push_str(&format!("{i},"));
                }
                let d1 = t1.elapsed();

                let t2 = Instant::now();
                let mut b = String::with_capacity(N * 6);
                for i in 0..N {
                    let _ = write!(&mut b, "{i},");
                }
                let d2 = t2.elapsed();

                assert_eq!(a, b);
                println!("push_str(&format!(...)): {d1:>10?} ({} bytes)", a.len());
                println!("with_capacity + write! : {d2:>10?} ({} bytes)", b.len());
            }

            """, profile: .release)
        ),
        PlaygroundExperiment(
            id: "cmp-clone-borrow",
            category: .compare,
            title: "Clonar vs emprestar &str",
            summary: "Mostra o impacto de clonar textos em comparação a trabalhar com fatias.",
            workspace: .single("""
            use std::time::Instant;

            fn main() {
                let linhas: Vec<String> = (0..50_000).map(|i| format!("estacao_{i}:{}", i * 3)).collect();

                let t1 = Instant::now();
                let mut total1 = 0usize;
                for l in &linhas {
                    let copia = l.clone();
                    if let Some((nome, _)) = copia.split_once(':') {
                        total1 += nome.len();
                    }
                }
                let d1 = t1.elapsed();

                let t2 = Instant::now();
                let mut total2 = 0usize;
                for l in &linhas {
                    if let Some((nome, _)) = l.split_once(':') {
                        total2 += nome.len();
                    }
                }
                let d2 = t2.elapsed();

                assert_eq!(total1, total2);
                println!("Clonando cada linha : {d1:>10?} (total = {total1})");
                println!("Emprestando &str    : {d2:>10?} (total = {total2})");
            }

            """, profile: .release)
        ),

        // Múltiplos arquivos e Cargo
        PlaygroundExperiment(
            id: "multi-mod",
            category: .cargo,
            title: "Módulos em vários arquivos",
            summary: "Separa funções em `estatisticas.rs` e importa com `mod` direto no `rustc`.",
            workspace: PlaygroundWorkspace(
                files: [
                    PlaygroundFile(name: "main.rs", content: """
                    mod estatisticas;

                    fn main() {
                        let notas = [7.5, 9.0, 8.5, 10.0, 6.0];
                        println!("Notas  : {notas:?}");
                        println!("Média  : {:.2}", estatisticas::media(&notas).unwrap_or(0.0));
                        println!("Extremos: {:?}", estatisticas::extremos(&notas));
                    }

                    """),
                    PlaygroundFile(name: "estatisticas.rs", content: """
                    pub fn media(valores: &[f64]) -> Option<f64> {
                        if valores.is_empty() {
                            return None;
                        }
                        Some(valores.iter().sum::<f64>() / valores.len() as f64)
                    }

                    pub fn extremos(valores: &[f64]) -> Option<(f64, f64)> {
                        let primeiro = *valores.first()?;
                        let (mut min, mut max) = (primeiro, primeiro);
                        for &v in &valores[1..] {
                            if v < min { min = v; }
                            if v > max { max = v; }
                        }
                        Some((min, max))
                    }

                    """)
                ],
                activeFile: "main.rs",
                engine: .rustc
            )
        ),
        PlaygroundExperiment(
            id: "cargo-lib-tests",
            category: .cargo,
            title: "Biblioteca e testes com Cargo",
            summary: "Projeto Cargo com `lib.rs`, `main.rs` e testes unitários (use Executar ou Testar).",
            workspace: PlaygroundWorkspace(
                files: [
                    PlaygroundFile(name: "main.rs", content: """
                    use playground::Temperatura;

                    fn main() {
                        let t = Temperatura::celsius(25.0);
                        println!("{:.1} °C = {:.1} °F", t.em_celsius(), t.em_fahrenheit());
                    }

                    """),
                    PlaygroundFile(name: "lib.rs", content: """
                    #[derive(Debug, Clone, Copy, PartialEq)]
                    pub struct Temperatura(f64);

                    impl Temperatura {
                        pub fn celsius(c: f64) -> Self {
                            Self(c)
                        }

                        pub fn em_celsius(self) -> f64 {
                            self.0
                        }

                        pub fn em_fahrenheit(self) -> f64 {
                            self.0 * 9.0 / 5.0 + 32.0
                        }
                    }

                    #[cfg(test)]
                    mod tests {
                        use super::*;

                        #[test]
                        fn congelamento_e_ebulicao() {
                            assert_eq!(Temperatura::celsius(0.0).em_fahrenheit(), 32.0);
                            assert_eq!(Temperatura::celsius(100.0).em_fahrenheit(), 212.0);
                        }
                    }

                    """),
                    PlaygroundFile(name: "Cargo.toml", content: PlaygroundWorkspace.defaultCargoToml)
                ],
                activeFile: "main.rs",
                engine: .cargo
            )
        ),
        PlaygroundExperiment(
            id: "cargo-stdin-csv",
            category: .cargo,
            title: "Relatório via stdin com Cargo",
            summary: "Combina Cargo, módulo separado (`parser.rs`) e leitura da entrada padrão.",
            workspace: PlaygroundWorkspace(
                files: [
                    PlaygroundFile(name: "main.rs", content: """
                    mod parser;

                    use std::collections::BTreeMap;
                    use std::io::{self, BufRead};

                    fn main() {
                        let mut totais: BTreeMap<String, i64> = BTreeMap::new();
                        for (i, linha) in io::stdin().lock().lines().map_while(Result::ok).enumerate() {
                            if linha.trim().is_empty() { continue; }
                            match parser::ler_linha(&linha) {
                                Ok((nome, valor)) => *totais.entry(nome.to_string()).or_insert(0) += i64::from(valor),
                                Err(msg) => eprintln!("linha {} ignorada: {msg}", i + 1),
                            }
                        }
                        for (nome, total) in totais {
                            println!("{nome}: {total}");
                        }
                    }

                    """),
                    PlaygroundFile(name: "parser.rs", content: """
                    pub fn ler_linha(linha: &str) -> Result<(&str, i32), &'static str> {
                        let (nome, bruto) = linha.split_once(',').ok_or("sem vírgula")?;
                        let nome = nome.trim();
                        if nome.is_empty() {
                            return Err("nome vazio");
                        }
                        let valor = bruto.trim().parse::<i32>().map_err(|_| "número inválido")?;
                        Ok((nome, valor))
                    }

                    #[cfg(test)]
                    mod tests {
                        use super::*;

                        #[test]
                        fn interpreta_espacos() {
                            assert_eq!(ler_linha(" Sol , 15 "), Ok(("Sol", 15)));
                            assert_eq!(ler_linha("sem_virgula"), Err("sem vírgula"));
                        }
                    }

                    """),
                    PlaygroundFile(name: "Cargo.toml", content: PlaygroundWorkspace.defaultCargoToml)
                ],
                activeFile: "main.rs",
                stdin: "Sol, 12\nLua, -3\nSol, 8\nMarte, 25\n",
                engine: .cargo
            )
        ),
    ]

    // MARK: - English library

    private static let englishLibrary: [PlaygroundExperiment] = [
        // Basics & stdin
        PlaygroundExperiment(
            id: "hello",
            category: .basics,
            title: "Hello, world",
            summary: "Simple starting point with variables and formatting.",
            workspace: .single(starter(.en))
        ),
        PlaygroundExperiment(
            id: "stdin-lines",
            category: .basics,
            title: "Reading lines from stdin",
            summary: "Reads lines from the Input (stdin) tab, numbers them and summarizes.",
            workspace: .single("""
            use std::io::{self, BufRead};

            fn main() {
                let mut lines = 0usize;
                let mut words = 0usize;
                for (i, line) in io::stdin().lock().lines().map_while(Result::ok).enumerate() {
                    let text = line.trim();
                    if text.is_empty() {
                        continue;
                    }
                    lines += 1;
                    words += text.split_whitespace().count();
                    println!("{:>2}: {}", i + 1, text);
                }
                println!("---");
                println!("Non-empty lines: {lines} | Words: {words}");
            }

            """, stdin: "Ferris loves memory safety\n\nRust checks borrows before running\nTry editing this input\n")
        ),
        PlaygroundExperiment(
            id: "stdin-calc",
            category: .basics,
            title: "Calculator via stdin",
            summary: "Evaluates line-by-line expressions directly from standard input.",
            workspace: .single("""
            use std::io::{self, BufRead};

            fn evaluate(line: &str) -> Result<f64, String> {
                let parts: Vec<&str> = line.split_whitespace().collect();
                if parts.len() != 3 {
                    return Err("use: <number> <op> <number>".into());
                }
                let a: f64 = parts[0].parse().map_err(|_| format!("invalid number: {}", parts[0]))?;
                let b: f64 = parts[2].parse().map_err(|_| format!("invalid number: {}", parts[2]))?;
                match parts[1] {
                    "+" => Ok(a + b),
                    "-" => Ok(a - b),
                    "*" => Ok(a * b),
                    "/" if b == 0.0 => Err("division by zero".into()),
                    "/" => Ok(a / b),
                    op => Err(format!("unknown operator: {op}")),
                }
            }

            fn main() {
                for line in io::stdin().lock().lines().map_while(Result::ok) {
                    let clean = line.trim();
                    if clean.is_empty() { continue; }
                    match evaluate(clean) {
                        Ok(r) => println!("{clean} = {r}"),
                        Err(e) => println!("{clean} -> error: {e}"),
                    }
                }
            }

            """, stdin: "12 + 30\n100 / 4\n7 * 6\n5 / 0\n")
        ),
        PlaygroundExperiment(
            id: "loop-value",
            category: .basics,
            title: "A loop with a value",
            summary: "Uses `break` to return a value out of a `loop`.",
            workspace: .single("""
            fn main() {
                let mut n = 27u64;
                let mut steps = 0;
                let end = loop {
                    if n == 1 {
                        break steps;
                    }
                    n = if n % 2 == 0 { n / 2 } else { 3 * n + 1 };
                    steps += 1;
                };
                println!("Collatz of 27 reaches 1 in {end} steps");
            }

            """)
        ),
        PlaygroundExperiment(
            id: "move-borrow",
            category: .basics,
            title: "Move and borrow",
            summary: "Uncomment the last line to trigger error E0382.",
            workspace: .single("""
            fn size(s: &String) -> usize {
                s.len()
            }

            fn main() {
                let a = String::from("rustacean");
                let n = size(&a); // borrows: a is still valid
                let b = a;        // moves: a is no longer valid
                println!("{b} has {n} bytes");
                // println!("{a}"); // uncomment this line and read error E0382
            }

            """)
        ),
        PlaygroundExperiment(
            id: "panic-runtime",
            category: .basics,
            title: "A panic at run time",
            summary: "Shows the panic panel when indexing past a vector's length.",
            workspace: .single("""
            fn main() {
                let v = vec![10, 20, 30];
                let i = v.len();
                println!("the last one is {}", v[i - 1]);
                println!("and after it comes {}", v[i]);
            }

            """),
            expectPanic: true
        ),

        // Memory & allocation
        PlaygroundExperiment(
            id: "type-sizes",
            category: .memory,
            title: "Sizes, alignment & niche",
            summary: "Inspects `size_of`, `align_of` and `Option` niche optimization.",
            workspace: .single("""
            use std::mem::{align_of, size_of};
            use std::num::NonZeroU32;

            fn show<T>(name: &str) {
                println!("{name:<22} size = {:>2} B | align = {:>2} B", size_of::<T>(), align_of::<T>());
            }

            fn main() {
                show::<bool>("bool");
                show::<char>("char");
                show::<u32>("u32");
                show::<Option<u32>>("Option<u32>");
                show::<NonZeroU32>("NonZeroU32");
                show::<Option<NonZeroU32>>("Option<NonZeroU32>");
                show::<&u32>("&u32");
                show::<Option<&u32>>("Option<&u32>");
                show::<Box<u32>>("Box<u32>");
                show::<Option<Box<u32>>>("Option<Box<u32>>");
                show::<&str>("&str");
                show::<String>("String");
                show::<Vec<u8>>("Vec<u8>");
            }

            """)
        ),
        PlaygroundExperiment(
            id: "struct-layout",
            category: .memory,
            title: "Field order and padding",
            summary: "Compares default Rust field reordering against `#[repr(C)]`.",
            workspace: .single("""
            use std::mem::size_of;

            #[allow(dead_code)]
            #[repr(C)]
            struct SpreadC { a: u8, b: u64, c: u8 }

            #[allow(dead_code)]
            #[repr(C)]
            struct GroupedC { b: u64, a: u8, c: u8 }

            #[allow(dead_code)]
            struct DefaultRust { a: u8, b: u64, c: u8 }

            fn main() {
                println!("repr(C) spread  (u8, u64, u8): {} bytes", size_of::<SpreadC>());
                println!("repr(C) grouped (u64, u8, u8): {} bytes", size_of::<GroupedC>());
                println!("Default Rust layout          : {} bytes", size_of::<DefaultRust>());
                println!();
                println!("With the default layout, rustc can reorder fields to shrink padding.");
            }

            """)
        ),
        PlaygroundExperiment(
            id: "vec-realloc",
            category: .memory,
            title: "Vec growth & reallocations",
            summary: "Watches the heap pointer move as capacity grows.",
            workspace: .single("""
            fn trace(label: &str, mut v: Vec<i32>, total: usize) {
                let mut reallocs = 0usize;
                let mut last_ptr = v.as_ptr();
                let mut last_cap = v.capacity();
                for i in 0..total as i32 {
                    v.push(i);
                    if v.capacity() != last_cap {
                        let moved = v.as_ptr() != last_ptr;
                        if moved { reallocs += 1; }
                        println!("{label:<16} len={:>2} cap={:>2} ptr={:p} {}", v.len(), v.capacity(), v.as_ptr(), if moved { "(reallocated)" } else { "" });
                        last_ptr = v.as_ptr();
                        last_cap = v.capacity();
                    }
                }
                println!("=> {label}: {reallocs} heap buffer moves\\n");
            }

            fn main() {
                trace("Vec::new()", Vec::new(), 33);
                trace("with_capacity(33)", Vec::with_capacity(33), 33);
            }

            """)
        ),
        PlaygroundExperiment(
            id: "cow-borrow",
            category: .memory,
            title: "String, &str and Cow<str>",
            summary: "Skips heap allocation when the input already needs no changes.",
            workspace: .single("""
            use std::borrow::Cow;

            fn collapse_spaces(text: &str) -> Cow<'_, str> {
                if text.contains("  ") {
                    let clean = text.split_whitespace().collect::<Vec<_>>().join(" ");
                    Cow::Owned(clean)
                } else {
                    Cow::Borrowed(text)
                }
            }

            fn main() {
                for input in ["Zero-copy Rust", "Rust   with   spaces"] {
                    let res = collapse_spaces(input);
                    let mode = match &res {
                        Cow::Borrowed(_) => "borrowed (0 allocations)",
                        Cow::Owned(_) => "owned (new String)",
                    };
                    println!("{input:?} => {res:?} [{mode}]");
                }
            }

            """)
        ),
        PlaygroundExperiment(
            id: "smart-ptrs",
            category: .memory,
            title: "Box, Rc and Arc in memory",
            summary: "Compares stack footprints, heap pointers and reference counts.",
            workspace: .single("""
            use std::mem::size_of_val;
            use std::rc::Rc;
            use std::sync::Arc;

            fn main() {
                let b = Box::new([1u64; 8]);
                let rc1 = Rc::new(String::from("shared"));
                let rc2 = Rc::clone(&rc1);
                let weak = Rc::downgrade(&rc1);
                let arc1 = Arc::new(42i64);
                let arc2 = Arc::clone(&arc1);

                println!("Box<[u64; 8]>: stack = {} B, heap data = {} B, ptr = {:p}", size_of_val(&b), size_of_val(&*b), &*b);
                println!("Rc<String>   : stack = {} B, ptr1 == ptr2? {}, strong = {}, weak = {}",
                    size_of_val(&rc1), Rc::ptr_eq(&rc1, &rc2), Rc::strong_count(&rc1), Rc::weak_count(&rc1));
                println!("Weak alive?  : {}", weak.upgrade().is_some());
                println!("Arc<i64>     : stack = {} B, ptr1 == ptr2? {}, strong = {}",
                    size_of_val(&arc1), Arc::ptr_eq(&arc1, &arc2), Arc::strong_count(&arc1));
            }

            """)
        ),

        // Compare implementations
        PlaygroundExperiment(
            id: "cmp-capacity",
            category: .compare,
            title: "Vec::new vs with_capacity",
            summary: "Compares elapsed time for 200k pushes (try switching Debug/Release).",
            workspace: .single("""
            use std::time::Instant;

            fn measure<F: FnOnce() -> Vec<usize>>(label: &str, f: F) {
                let start = Instant::now();
                let v = f();
                let elapsed = start.elapsed();
                println!("{label:<22} len={} cap={} time={elapsed:?}", v.len(), v.capacity());
            }

            fn main() {
                const N: usize = 200_000;
                measure("Vec::new()", || {
                    let mut v = Vec::new();
                    for i in 0..N { v.push(i); }
                    v
                });
                measure("Vec::with_capacity", || {
                    let mut v = Vec::with_capacity(N);
                    for i in 0..N { v.push(i); }
                    v
                });
            }

            """, profile: .release)
        ),
        PlaygroundExperiment(
            id: "cmp-lookup",
            category: .compare,
            title: "Lookup: Vec vs HashSet vs BTreeSet",
            summary: "Compares 2,000 lookups across 10,000 items in standard collections.",
            workspace: .single("""
            use std::collections::{BTreeSet, HashSet};
            use std::time::Instant;

            fn main() {
                let data: Vec<u32> = (0..10_000).collect();
                let hash: HashSet<u32> = data.iter().copied().collect();
                let tree: BTreeSet<u32> = data.iter().copied().collect();
                let queries: Vec<u32> = (0..2_000).map(|i| i * 7 % 12_000).collect();

                let t1 = Instant::now();
                let a = queries.iter().filter(|x| data.contains(x)).count();
                let d1 = t1.elapsed();

                let t2 = Instant::now();
                let b = queries.iter().filter(|x| tree.contains(x)).count();
                let d2 = t2.elapsed();

                let t3 = Instant::now();
                let c = queries.iter().filter(|x| hash.contains(x)).count();
                let d3 = t3.elapsed();

                assert_eq!(a, b);
                assert_eq!(b, c);
                println!("Vec::contains      O(n)    : {d1:>10?} ({a} hits)");
                println!("BTreeSet::contains O(log n): {d2:>10?} ({b} hits)");
                println!("HashSet::contains  O(1)    : {d3:>10?} ({c} hits)");
            }

            """, profile: .release)
        ),
        PlaygroundExperiment(
            id: "cmp-iter-collect",
            category: .compare,
            title: "Lazy iterator vs collect",
            summary: "Compares zero-allocation chaining against intermediate vectors.",
            workspace: .single("""
            use std::time::Instant;

            fn main() {
                let data: Vec<u64> = (1..=300_000).collect();

                let t1 = Instant::now();
                let evens: Vec<u64> = data.iter().copied().filter(|x| x % 2 == 0).collect();
                let squares: Vec<u64> = evens.iter().map(|x| x * x).collect();
                let sum1: u64 = squares.iter().sum();
                let d1 = t1.elapsed();

                let t2 = Instant::now();
                let sum2: u64 = data.iter().copied().filter(|x| x % 2 == 0).map(|x| x * x).sum();
                let d2 = t2.elapsed();

                assert_eq!(sum1, sum2);
                println!("With 2 intermediate collect(): {d1:>10?} (sum = {sum1})");
                println!("Chained lazy iterator        : {d2:>10?} (sum = {sum2})");
            }

            """, profile: .release)
        ),
        PlaygroundExperiment(
            id: "cmp-string-build",
            category: .compare,
            title: "Building text: format! vs push_str",
            summary: "Compares allocating every step against reusing a pre-sized buffer.",
            workspace: .single("""
            use std::fmt::Write;
            use std::time::Instant;

            fn main() {
                const N: usize = 25_000;

                let t1 = Instant::now();
                let mut a = String::new();
                for i in 0..N {
                    a.push_str(&format!("{i},"));
                }
                let d1 = t1.elapsed();

                let t2 = Instant::now();
                let mut b = String::with_capacity(N * 6);
                for i in 0..N {
                    let _ = write!(&mut b, "{i},");
                }
                let d2 = t2.elapsed();

                assert_eq!(a, b);
                println!("push_str(&format!(...)): {d1:>10?} ({} bytes)", a.len());
                println!("with_capacity + write! : {d2:>10?} ({} bytes)", b.len());
            }

            """, profile: .release)
        ),
        PlaygroundExperiment(
            id: "cmp-clone-borrow",
            category: .compare,
            title: "Cloning vs borrowing &str",
            summary: "Shows the cost of cloning strings compared to slicing in place.",
            workspace: .single("""
            use std::time::Instant;

            fn main() {
                let lines: Vec<String> = (0..50_000).map(|i| format!("station_{i}:{}", i * 3)).collect();

                let t1 = Instant::now();
                let mut total1 = 0usize;
                for l in &lines {
                    let copy = l.clone();
                    if let Some((name, _)) = copy.split_once(':') {
                        total1 += name.len();
                    }
                }
                let d1 = t1.elapsed();

                let t2 = Instant::now();
                let mut total2 = 0usize;
                for l in &lines {
                    if let Some((name, _)) = l.split_once(':') {
                        total2 += name.len();
                    }
                }
                let d2 = t2.elapsed();

                assert_eq!(total1, total2);
                println!("Cloning every line: {d1:>10?} (total = {total1})");
                println!("Borrowing &str    : {d2:>10?} (total = {total2})");
            }

            """, profile: .release)
        ),

        // Multi-file & Cargo
        PlaygroundExperiment(
            id: "multi-mod",
            category: .cargo,
            title: "Multi-file modules",
            summary: "Splits helpers into `stats.rs` and loads them with `mod` via `rustc`.",
            workspace: PlaygroundWorkspace(
                files: [
                    PlaygroundFile(name: "main.rs", content: """
                    mod stats;

                    fn main() {
                        let scores = [7.5, 9.0, 8.5, 10.0, 6.0];
                        println!("Scores : {scores:?}");
                        println!("Mean   : {:.2}", stats::mean(&scores).unwrap_or(0.0));
                        println!("Bounds : {:?}", stats::bounds(&scores));
                    }

                    """),
                    PlaygroundFile(name: "stats.rs", content: """
                    pub fn mean(values: &[f64]) -> Option<f64> {
                        if values.is_empty() {
                            return None;
                        }
                        Some(values.iter().sum::<f64>() / values.len() as f64)
                    }

                    pub fn bounds(values: &[f64]) -> Option<(f64, f64)> {
                        let first = *values.first()?;
                        let (mut min, mut max) = (first, first);
                        for &v in &values[1..] {
                            if v < min { min = v; }
                            if v > max { max = v; }
                        }
                        Some((min, max))
                    }

                    """)
                ],
                activeFile: "main.rs",
                engine: .rustc
            )
        ),
        PlaygroundExperiment(
            id: "cargo-lib-tests",
            category: .cargo,
            title: "Library & tests with Cargo",
            summary: "Cargo project with `lib.rs`, `main.rs` and unit tests (try Run or Test).",
            workspace: PlaygroundWorkspace(
                files: [
                    PlaygroundFile(name: "main.rs", content: """
                    use playground::Temperature;

                    fn main() {
                        let t = Temperature::celsius(25.0);
                        println!("{:.1} °C = {:.1} °F", t.as_celsius(), t.as_fahrenheit());
                    }

                    """),
                    PlaygroundFile(name: "lib.rs", content: """
                    #[derive(Debug, Clone, Copy, PartialEq)]
                    pub struct Temperature(f64);

                    impl Temperature {
                        pub fn celsius(c: f64) -> Self {
                            Self(c)
                        }

                        pub fn as_celsius(self) -> f64 {
                            self.0
                        }

                        pub fn as_fahrenheit(self) -> f64 {
                            self.0 * 9.0 / 5.0 + 32.0
                        }
                    }

                    #[cfg(test)]
                    mod tests {
                        use super::*;

                        #[test]
                        fn freezing_and_boiling() {
                            assert_eq!(Temperature::celsius(0.0).as_fahrenheit(), 32.0);
                            assert_eq!(Temperature::celsius(100.0).as_fahrenheit(), 212.0);
                        }
                    }

                    """),
                    PlaygroundFile(name: "Cargo.toml", content: PlaygroundWorkspace.defaultCargoToml)
                ],
                activeFile: "main.rs",
                engine: .cargo
            )
        ),
        PlaygroundExperiment(
            id: "cargo-stdin-csv",
            category: .cargo,
            title: "Stdin report with Cargo",
            summary: "Combines Cargo, a separate `parser.rs` module and standard input.",
            workspace: PlaygroundWorkspace(
                files: [
                    PlaygroundFile(name: "main.rs", content: """
                    mod parser;

                    use std::collections::BTreeMap;
                    use std::io::{self, BufRead};

                    fn main() {
                        let mut totals: BTreeMap<String, i64> = BTreeMap::new();
                        for (i, line) in io::stdin().lock().lines().map_while(Result::ok).enumerate() {
                            if line.trim().is_empty() { continue; }
                            match parser::parse_line(&line) {
                                Ok((name, value)) => *totals.entry(name.to_string()).or_insert(0) += i64::from(value),
                                Err(msg) => eprintln!("line {} skipped: {msg}", i + 1),
                            }
                        }
                        for (name, total) in totals {
                            println!("{name}: {total}");
                        }
                    }

                    """),
                    PlaygroundFile(name: "parser.rs", content: """
                    pub fn parse_line(line: &str) -> Result<(&str, i32), &'static str> {
                        let (name, raw) = line.split_once(',').ok_or("missing comma")?;
                        let name = name.trim();
                        if name.is_empty() {
                            return Err("empty name");
                        }
                        let value = raw.trim().parse::<i32>().map_err(|_| "invalid number")?;
                        Ok((name, value))
                    }

                    #[cfg(test)]
                    mod tests {
                        use super::*;

                        #[test]
                        fn trims_whitespace() {
                            assert_eq!(parse_line(" Sol , 15 "), Ok(("Sol", 15)));
                            assert_eq!(parse_line("no_comma"), Err("missing comma"));
                        }
                    }

                    """),
                    PlaygroundFile(name: "Cargo.toml", content: PlaygroundWorkspace.defaultCargoToml)
                ],
                activeFile: "main.rs",
                stdin: "Sol, 12\nLua, -3\nSol, 8\nMars, 25\n",
                engine: .cargo
            )
        ),
    ]
}
