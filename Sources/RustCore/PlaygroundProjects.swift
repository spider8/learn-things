import Foundation
import LearnCore

extension PlaygroundExperiment {
    // MARK: - Projetos práticos (Fase 4 — Português)

    static let portugueseProjects: [PlaygroundExperiment] = [
        PlaygroundExperiment(
            id: "proj-calc",
            category: .projects,
            title: "Projeto: Calculadora de terminal",
            summary: "Parser com precedência, parênteses, unário e REPL via `stdin`.",
            workspace: PlaygroundWorkspace(
                files: [
                    PlaygroundFile(name: "main.rs", content: """
                    use std::io::{self, BufRead};

                    fn main() {
                        for linha in io::stdin().lock().lines().map_while(Result::ok) {
                            let expr = linha.trim();
                            if expr.is_empty() { continue; }
                            match playground::avaliar(expr) {
                                Ok(v) => println!("{expr} = {v}"),
                                Err(e) => println!("{expr} -> erro: {e:?}"),
                            }
                        }
                    }

                    """),
                    PlaygroundFile(name: "lib.rs", content: """
                    #[derive(Debug, PartialEq, Eq)]
                    pub enum ErroCalc { DivisaoPorZero, SintaxeInvalida }

                    #[derive(Clone, Copy, PartialEq)]
                    enum Tok { Num(f64), Mais, Menos, Vezes, Div, Abre, Fecha }

                    fn tokenizar(s: &str) -> Result<Vec<Tok>, ErroCalc> {
                        let (mut out, b, mut i) = (Vec::new(), s.as_bytes(), 0);
                        while i < b.len() {
                            match b[i] {
                                b' ' | b'\\t' => i += 1,
                                b'+' => { out.push(Tok::Mais); i += 1; }
                                b'-' => { out.push(Tok::Menos); i += 1; }
                                b'*' => { out.push(Tok::Vezes); i += 1; }
                                b'/' => { out.push(Tok::Div); i += 1; }
                                b'(' => { out.push(Tok::Abre); i += 1; }
                                b')' => { out.push(Tok::Fecha); i += 1; }
                                b'0'..=b'9' | b'.' => {
                                    let ini = i;
                                    while i < b.len() && (b[i].is_ascii_digit() || b[i] == b'.') { i += 1; }
                                    let n: f64 = s[ini..i].parse().map_err(|_| ErroCalc::SintaxeInvalida)?;
                                    out.push(Tok::Num(n));
                                }
                                _ => return Err(ErroCalc::SintaxeInvalida),
                            }
                        }
                        Ok(out)
                    }

                    struct Parser { toks: Vec<Tok>, pos: usize }

                    impl Parser {
                        fn peek(&self) -> Option<Tok> { self.toks.get(self.pos).copied() }
                        fn next(&mut self) -> Option<Tok> { let t = self.peek()?; self.pos += 1; Some(t) }
                        fn expr(&mut self) -> Result<f64, ErroCalc> {
                            let mut v = self.termo()?;
                            while let Some(op @ (Tok::Mais | Tok::Menos)) = self.peek() {
                                self.next();
                                let d = self.termo()?;
                                v = if op == Tok::Mais { v + d } else { v - d };
                            }
                            Ok(v)
                        }
                        fn termo(&mut self) -> Result<f64, ErroCalc> {
                            let mut v = self.fator()?;
                            while let Some(op @ (Tok::Vezes | Tok::Div)) = self.peek() {
                                self.next();
                                let d = self.fator()?;
                                if op == Tok::Div {
                                    if d == 0.0 { return Err(ErroCalc::DivisaoPorZero); }
                                    v /= d;
                                } else {
                                    v *= d;
                                }
                            }
                            Ok(v)
                        }
                        fn fator(&mut self) -> Result<f64, ErroCalc> {
                            match self.next() {
                                Some(Tok::Num(n)) => Ok(n),
                                Some(Tok::Menos) => Ok(-self.fator()?),
                                Some(Tok::Abre) => {
                                    let v = self.expr()?;
                                    if self.next() != Some(Tok::Fecha) { return Err(ErroCalc::SintaxeInvalida); }
                                    Ok(v)
                                }
                                _ => Err(ErroCalc::SintaxeInvalida),
                            }
                        }
                    }

                    pub fn avaliar(entrada: &str) -> Result<f64, ErroCalc> {
                        let toks = tokenizar(entrada)?;
                        if toks.is_empty() { return Err(ErroCalc::SintaxeInvalida); }
                        let mut p = Parser { toks, pos: 0 };
                        let r = p.expr()?;
                        if p.pos != p.toks.len() { return Err(ErroCalc::SintaxeInvalida); }
                        Ok(r)
                    }

                    #[cfg(test)]
                    mod tests {
                        use super::*;

                        #[test]
                        fn precedencia_e_parenteses() {
                            assert_eq!(avaliar("2 + 3 * 4"), Ok(14.0));
                            assert_eq!(avaliar("-(2 + 3) * 4"), Ok(-20.0));
                            assert_eq!(avaliar("10 / 0"), Err(ErroCalc::DivisaoPorZero));
                        }
                    }

                    """),
                    PlaygroundFile(name: "Cargo.toml", content: PlaygroundWorkspace.defaultCargoToml)
                ],
                activeFile: "main.rs",
                stdin: "2 + 3 * 4\n(2 + 3) * 4.5\n-(8 - 2) / 3\n10 / (5 - 5)\n",
                engine: .cargo
            )
        ),
        PlaygroundExperiment(
            id: "proj-bank",
            category: .projects,
            title: "Projeto: Sistema bancário",
            summary: "Contas em centavos (`i64`), transferências atômicas e extrato via `stdin`.",
            workspace: PlaygroundWorkspace(
                files: [
                    PlaygroundFile(name: "main.rs", content: """
                    use std::io::{self, BufRead};
                    use playground::{Banco, formatar_reais};

                    fn main() {
                        let mut banco = Banco::new();
                        for linha in io::stdin().lock().lines().map_while(Result::ok) {
                            let partes: Vec<&str> = linha.split_whitespace().collect();
                            match partes.as_slice() {
                                ["abrir", nome] => println!("abrir {nome}: {}", banco.abrir(nome)),
                                ["depositar", nome, v] => {
                                    let c: i64 = v.parse().unwrap_or(0);
                                    println!("depositar {nome}: {:?}", banco.depositar(nome, c));
                                }
                                ["transferir", de, para, v] => {
                                    let c: i64 = v.parse().unwrap_or(0);
                                    println!("transferir {de}->{para}: {:?}", banco.transferir(de, para, c));
                                }
                                _ => {}
                            }
                        }
                        println!("--- Saldos ---");
                        for (nome, centavos) in banco.saldos() {
                            println!("{nome:<10} {}", formatar_reais(centavos));
                        }
                        println!("--- Extrato ({} ops) ---", banco.historico().len());
                        for item in banco.historico() {
                            println!("  {item}");
                        }
                    }

                    """),
                    PlaygroundFile(name: "lib.rs", content: """
                    use std::collections::BTreeMap;

                    #[derive(Debug, PartialEq, Eq)]
                    pub enum ErroBanco { ValorInvalido, ContaInexistente, SaldoInsuficiente, MesmaConta }

                    pub struct Banco {
                        contas: BTreeMap<String, i64>,
                        log: Vec<String>,
                    }

                    pub fn formatar_reais(centavos: i64) -> String {
                        format!("R$ {}.{:02}", centavos / 100, (centavos % 100).abs())
                    }

                    impl Default for Banco {
                        fn default() -> Self { Self::new() }
                    }

                    impl Banco {
                        pub fn new() -> Self { Self { contas: BTreeMap::new(), log: Vec::new() } }

                        pub fn abrir(&mut self, nome: &str) -> bool {
                            let n = nome.trim();
                            if n.is_empty() || self.contas.contains_key(n) { return false; }
                            self.contas.insert(n.to_string(), 0);
                            true
                        }

                        pub fn depositar(&mut self, conta: &str, centavos: i64) -> Result<i64, ErroBanco> {
                            if centavos <= 0 { return Err(ErroBanco::ValorInvalido); }
                            let s = self.contas.get_mut(conta).ok_or(ErroBanco::ContaInexistente)?;
                            *s += centavos;
                            let novo = *s;
                            self.log.push(format!("+{} em {conta}", formatar_reais(centavos)));
                            Ok(novo)
                        }

                        pub fn transferir(&mut self, de: &str, para: &str, centavos: i64) -> Result<(), ErroBanco> {
                            if centavos <= 0 { return Err(ErroBanco::ValorInvalido); }
                            if de == para { return Err(ErroBanco::MesmaConta); }
                            let origem = self.contas.get(de).copied().ok_or(ErroBanco::ContaInexistente)?;
                            if !self.contas.contains_key(para) { return Err(ErroBanco::ContaInexistente); }
                            if origem < centavos { return Err(ErroBanco::SaldoInsuficiente); }
                            *self.contas.get_mut(de).unwrap() -= centavos;
                            *self.contas.get_mut(para).unwrap() += centavos;
                            self.log.push(format!("{de} -> {para}: {}", formatar_reais(centavos)));
                            Ok(())
                        }

                        pub fn saldos(&self) -> Vec<(&str, i64)> {
                            self.contas.iter().map(|(k, &v)| (k.as_str(), v)).collect()
                        }

                        pub fn historico(&self) -> &[String] { &self.log }
                    }

                    #[cfg(test)]
                    mod tests {
                        use super::*;

                        #[test]
                        fn transferencia_atomica() {
                            let mut b = Banco::new();
                            b.abrir("Ana");
                            b.abrir("Bia");
                            b.depositar("Ana", 10_000).unwrap();
                            assert_eq!(b.transferir("Ana", "Ghost", 500), Err(ErroBanco::ContaInexistente));
                            assert_eq!(b.transferir("Ana", "Bia", 3_500), Ok(()));
                            assert_eq!(b.saldos(), vec![("Ana", 6_500), ("Bia", 3_500)]);
                        }
                    }

                    """),
                    PlaygroundFile(name: "Cargo.toml", content: PlaygroundWorkspace.defaultCargoToml)
                ],
                activeFile: "main.rs",
                stdin: "abrir Ana\nabrir Bia\ndepositar Ana 15000\ntransferir Ana Bia 4250\ntransferir Ana Fantasma 100\n",
                engine: .cargo
            )
        ),
        PlaygroundExperiment(
            id: "proj-text",
            category: .projects,
            title: "Projeto: Analisador de texto",
            summary: "Conta linhas, palavras Unicode e ranking de frequência a partir do `stdin`.",
            workspace: PlaygroundWorkspace(
                files: [
                    PlaygroundFile(name: "main.rs", content: """
                    use std::io::{self, Read};

                    fn main() {
                        let mut texto = String::new();
                        let _ = io::stdin().read_to_string(&mut texto);
                        let rel = playground::analisar(&texto, 5);
                        println!("Linhas     : {}", rel.linhas);
                        println!("Palavras   : {}", rel.palavras);
                        println!("Caracteres : {}", rel.caracteres);
                        println!("Top palavras:");
                        for (palavra, freq) in rel.principais {
                            println!("  {palavra:<14} {freq}");
                        }
                    }

                    """),
                    PlaygroundFile(name: "lib.rs", content: """
                    use std::collections::HashMap;

                    #[derive(Debug, PartialEq, Eq)]
                    pub struct RelatorioTexto {
                        pub linhas: usize,
                        pub palavras: usize,
                        pub caracteres: usize,
                        pub principais: Vec<(String, usize)>,
                    }

                    pub fn analisar(texto: &str, top: usize) -> RelatorioTexto {
                        let mut freq: HashMap<String, usize> = HashMap::new();
                        let mut total = 0usize;
                        for bruta in texto.split_whitespace() {
                            let limpa = bruta.trim_matches(|c: char| !c.is_alphanumeric()).to_lowercase();
                            if !limpa.is_empty() {
                                total += 1;
                                *freq.entry(limpa).or_insert(0) += 1;
                            }
                        }
                        let mut ranking: Vec<_> = freq.into_iter().collect();
                        ranking.sort_by(|a, b| b.1.cmp(&a.1).then_with(|| a.0.cmp(&b.0)));
                        ranking.truncate(top);
                        RelatorioTexto {
                            linhas: texto.lines().count(),
                            palavras: total,
                            caracteres: texto.chars().count(),
                            principais: ranking,
                        }
                    }

                    #[cfg(test)]
                    mod tests {
                        use super::*;

                        #[test]
                        fn normaliza_acentos() {
                            let r = analisar("Água, água! Café.", 2);
                            assert_eq!(r.palavras, 3);
                            assert_eq!(r.principais, vec![("água".into(), 2), ("café".into(), 1)]);
                        }
                    }

                    """),
                    PlaygroundFile(name: "Cargo.toml", content: PlaygroundWorkspace.defaultCargoToml)
                ],
                activeFile: "main.rs",
                stdin: "Rust garante segurança de memória sem coletor de lixo.\nSegurança e velocidade caminham juntas em Rust!\nÁgua limpa, código limpo, Rust limpo.\n",
                engine: .cargo
            )
        ),
        PlaygroundExperiment(
            id: "proj-tasks",
            category: .projects,
            title: "Projeto: Gerenciador de tarefas",
            summary: "Comandos CRUD via `stdin` e persistência em arquivo temporário.",
            workspace: PlaygroundWorkspace(
                files: [
                    PlaygroundFile(name: "main.rs", content: """
                    use std::io::{self, BufRead};
                    use playground::QuadroTarefas;

                    fn main() {
                        let mut quadro = QuadroTarefas::new();
                        for linha in io::stdin().lock().lines().map_while(Result::ok) {
                            let linha = linha.trim();
                            if let Some(titulo) = linha.strip_prefix("add ") {
                                if let Some(id) = quadro.adicionar(titulo) {
                                    println!("criada #{id}: {titulo}");
                                }
                            } else if let Some(raw) = linha.strip_prefix("done ") {
                                if let Ok(id) = raw.trim().parse::<u32>() {
                                    println!("concluída #{id}: {}", quadro.concluir(id));
                                }
                            } else if let Some(raw) = linha.strip_prefix("rm ") {
                                if let Ok(id) = raw.trim().parse::<u32>() {
                                    println!("removida #{id}: {}", quadro.remover(id));
                                }
                            }
                        }
                        let salvo = quadro.exportar();
                        println!("--- Arquivo salvo ---\\n{salvo}");
                        let recarregado = QuadroTarefas::importar(&salvo).unwrap();
                        println!("Pendentes após recarregar: {}", recarregado.pendentes().len());
                    }

                    """),
                    PlaygroundFile(name: "lib.rs", content: """
                    #[derive(Debug, Clone, PartialEq, Eq)]
                    pub struct Tarefa { pub id: u32, pub feita: bool, pub titulo: String }

                    #[derive(Debug, PartialEq, Eq)]
                    pub struct QuadroTarefas {
                        itens: Vec<Tarefa>,
                        proximo_id: u32,
                    }

                    impl Default for QuadroTarefas {
                        fn default() -> Self { Self::new() }
                    }

                    impl QuadroTarefas {
                        pub fn new() -> Self { Self { itens: Vec::new(), proximo_id: 1 } }

                        pub fn adicionar(&mut self, titulo: &str) -> Option<u32> {
                            let limpo = titulo.replace('|', " ");
                            let limpo = limpo.trim();
                            if limpo.is_empty() { return None; }
                            let id = self.proximo_id;
                            self.proximo_id += 1;
                            self.itens.push(Tarefa { id, feita: false, titulo: limpo.to_string() });
                            Some(id)
                        }

                        pub fn concluir(&mut self, id: u32) -> bool {
                            if let Some(t) = self.itens.iter_mut().find(|t| t.id == id) {
                                t.feita = true;
                                true
                            } else {
                                false
                            }
                        }

                        pub fn remover(&mut self, id: u32) -> bool {
                            let antes = self.itens.len();
                            self.itens.retain(|t| t.id != id);
                            self.itens.len() != antes
                        }

                        pub fn pendentes(&self) -> Vec<&Tarefa> {
                            self.itens.iter().filter(|t| !t.feita).collect()
                        }

                        pub fn exportar(&self) -> String {
                            self.itens.iter()
                                .map(|t| format!("{}|{}|{}", t.id, if t.feita { "x" } else { " " }, t.titulo))
                                .collect::<Vec<_>>()
                                .join("\\n")
                        }

                        pub fn importar(texto: &str) -> Result<Self, usize> {
                            let mut itens = Vec::new();
                            let mut max_id = 0u32;
                            for (i, linha) in texto.lines().enumerate() {
                                let n = i + 1;
                                if linha.trim().is_empty() { continue; }
                                let p: Vec<&str> = linha.splitn(3, '|').collect();
                                if p.len() != 3 { return Err(n); }
                                let id: u32 = p[0].trim().parse().map_err(|_| n)?;
                                if id == 0 || itens.iter().any(|t: &Tarefa| t.id == id) { return Err(n); }
                                let feita = match p[1] { "x" => true, " " => false, _ => return Err(n) };
                                let titulo = p[2].trim();
                                if titulo.is_empty() { return Err(n); }
                                max_id = max_id.max(id);
                                itens.push(Tarefa { id, feita, titulo: titulo.to_string() });
                            }
                            Ok(Self { itens, proximo_id: max_id + 1 })
                        }
                    }

                    #[cfg(test)]
                    mod tests {
                        use super::*;

                        #[test]
                        fn ida_e_volta() {
                            let mut q = QuadroTarefas::new();
                            let a = q.adicionar("Escrever testes").unwrap();
                            q.adicionar("Rodar clippy");
                            q.concluir(a);
                            let reloaded = QuadroTarefas::importar(&q.exportar()).unwrap();
                            assert_eq!(reloaded, q);
                            assert_eq!(reloaded.pendentes().len(), 1);
                        }
                    }

                    """),
                    PlaygroundFile(name: "Cargo.toml", content: PlaygroundWorkspace.defaultCargoToml)
                ],
                activeFile: "main.rs",
                stdin: "add Estudar ownership\nadd Criar projetos Cargo\nadd Revisar testes\ndone 1\nrm 2\nadd Explorar macros\n",
                engine: .cargo
            )
        ),
        PlaygroundExperiment(
            id: "proj-parallel",
            category: .projects,
            title: "Projeto: Processador paralelo",
            summary: "Cria arquivos temporários, processa em lotes paralelos e consolida o relatório.",
            workspace: PlaygroundWorkspace(
                files: [
                    PlaygroundFile(name: "main.rs", content: """
                    use std::fs;
                    use std::path::PathBuf;

                    fn main() {
                        let base = std::env::temp_dir().join(format!("learnrust-par-{}", std::process::id()));
                        let _ = fs::create_dir_all(&base);
                        let amostras = [
                            ("alpha.txt", "rust rapido seguro\\nsegunda linha"),
                            ("beta.txt", "threads canais mutex arc"),
                            ("gamma.txt", "um\\ndois\\ntres\\nquatro"),
                            ("delta.txt", "processamento paralelo com join"),
                        ];
                        let mut caminhos: Vec<PathBuf> = Vec::new();
                        for (nome, corpo) in amostras {
                            let p = base.join(nome);
                            fs::write(&p, corpo).unwrap();
                            caminhos.push(p);
                        }
                        let resumos = playground::processar_arquivos(caminhos, 2);
                        for r in &resumos {
                            println!("{:<10} linhas={:<2} palavras={:<2} bytes={}", r.nome, r.linhas, r.palavras, r.bytes);
                        }
                        let total_palavras: usize = resumos.iter().map(|r| r.palavras).sum();
                        println!("Total de palavras: {total_palavras}");
                        let _ = fs::remove_dir_all(&base);
                    }

                    """),
                    PlaygroundFile(name: "lib.rs", content: """
                    use std::fs;
                    use std::path::PathBuf;
                    use std::thread;

                    #[derive(Debug, Clone, PartialEq, Eq)]
                    pub struct ResumoArquivo {
                        pub nome: String,
                        pub linhas: usize,
                        pub palavras: usize,
                        pub bytes: usize,
                    }

                    pub fn processar_arquivos(caminhos: Vec<PathBuf>, workers: usize) -> Vec<ResumoArquivo> {
                        if caminhos.is_empty() { return Vec::new(); }
                        let n = workers.max(1).min(caminhos.len());
                        let tam = caminhos.len().div_ceil(n);
                        let mut iter = caminhos.into_iter();
                        let mut handles = Vec::new();
                        while handles.len() < n {
                            let lote: Vec<PathBuf> = iter.by_ref().take(tam).collect();
                            if lote.is_empty() { break; }
                            handles.push(thread::spawn(move || {
                                lote.into_iter().filter_map(|p| {
                                    let texto = fs::read_to_string(&p).ok()?;
                                    let nome = p.file_name()?.to_string_lossy().into_owned();
                                    Some(ResumoArquivo {
                                        nome,
                                        linhas: texto.lines().count(),
                                        palavras: texto.split_whitespace().count(),
                                        bytes: texto.len(),
                                    })
                                }).collect::<Vec<_>>()
                            }));
                        }
                        let mut todos: Vec<_> = handles.into_iter().flat_map(|h| h.join().unwrap()).collect();
                        todos.sort_by(|a, b| a.nome.cmp(&b.nome));
                        todos
                    }

                    #[cfg(test)]
                    mod tests {
                        use super::*;

                        #[test]
                        fn processa_e_ordena() {
                            let dir = std::env::temp_dir().join(format!("learnrust-test-{}", std::process::id()));
                            fs::create_dir_all(&dir).unwrap();
                            let a = dir.join("z.txt");
                            let b = dir.join("a.txt");
                            fs::write(&a, "um dois\\ntres").unwrap();
                            fs::write(&b, "quatro").unwrap();
                            let res = processar_arquivos(vec![a, b], 2);
                            let _ = fs::remove_dir_all(&dir);
                            assert_eq!(res.len(), 2);
                            assert_eq!(res[0].nome, "a.txt");
                            assert_eq!(res[1].palavras, 3);
                        }
                    }

                    """),
                    PlaygroundFile(name: "Cargo.toml", content: PlaygroundWorkspace.defaultCargoToml)
                ],
                activeFile: "main.rs",
                engine: .cargo
            )
        ),
    ]

    // MARK: - Practical projects (Phase 4 — English)

    static let englishProjects: [PlaygroundExperiment] = [
        PlaygroundExperiment(
            id: "proj-calc",
            category: .projects,
            title: "Project: Terminal calculator",
            summary: "Precedence parser with parentheses, unary minus and `stdin` REPL.",
            workspace: PlaygroundWorkspace(
                files: [
                    PlaygroundFile(name: "main.rs", content: """
                    use std::io::{self, BufRead};

                    fn main() {
                        for line in io::stdin().lock().lines().map_while(Result::ok) {
                            let expr = line.trim();
                            if expr.is_empty() { continue; }
                            match playground::evaluate(expr) {
                                Ok(v) => println!("{expr} = {v}"),
                                Err(e) => println!("{expr} -> error: {e:?}"),
                            }
                        }
                    }

                    """),
                    PlaygroundFile(name: "lib.rs", content: """
                    #[derive(Debug, PartialEq, Eq)]
                    pub enum CalcError { DivisionByZero, InvalidSyntax }

                    #[derive(Clone, Copy, PartialEq)]
                    enum Tok { Num(f64), Plus, Minus, Star, Slash, LParen, RParen }

                    fn tokenize(s: &str) -> Result<Vec<Tok>, CalcError> {
                        let (mut out, b, mut i) = (Vec::new(), s.as_bytes(), 0);
                        while i < b.len() {
                            match b[i] {
                                b' ' | b'\\t' => i += 1,
                                b'+' => { out.push(Tok::Plus); i += 1; }
                                b'-' => { out.push(Tok::Minus); i += 1; }
                                b'*' => { out.push(Tok::Star); i += 1; }
                                b'/' => { out.push(Tok::Slash); i += 1; }
                                b'(' => { out.push(Tok::LParen); i += 1; }
                                b')' => { out.push(Tok::RParen); i += 1; }
                                b'0'..=b'9' | b'.' => {
                                    let start = i;
                                    while i < b.len() && (b[i].is_ascii_digit() || b[i] == b'.') { i += 1; }
                                    let n: f64 = s[start..i].parse().map_err(|_| CalcError::InvalidSyntax)?;
                                    out.push(Tok::Num(n));
                                }
                                _ => return Err(CalcError::InvalidSyntax),
                            }
                        }
                        Ok(out)
                    }

                    struct Parser { toks: Vec<Tok>, pos: usize }

                    impl Parser {
                        fn peek(&self) -> Option<Tok> { self.toks.get(self.pos).copied() }
                        fn next(&mut self) -> Option<Tok> { let t = self.peek()?; self.pos += 1; Some(t) }
                        fn expr(&mut self) -> Result<f64, CalcError> {
                            let mut v = self.term()?;
                            while let Some(op @ (Tok::Plus | Tok::Minus)) = self.peek() {
                                self.next();
                                let r = self.term()?;
                                v = if op == Tok::Plus { v + r } else { v - r };
                            }
                            Ok(v)
                        }
                        fn term(&mut self) -> Result<f64, CalcError> {
                            let mut v = self.factor()?;
                            while let Some(op @ (Tok::Star | Tok::Slash)) = self.peek() {
                                self.next();
                                let r = self.factor()?;
                                if op == Tok::Slash {
                                    if r == 0.0 { return Err(CalcError::DivisionByZero); }
                                    v /= r;
                                } else {
                                    v *= r;
                                }
                            }
                            Ok(v)
                        }
                        fn factor(&mut self) -> Result<f64, CalcError> {
                            match self.next() {
                                Some(Tok::Num(n)) => Ok(n),
                                Some(Tok::Minus) => Ok(-self.factor()?),
                                Some(Tok::LParen) => {
                                    let v = self.expr()?;
                                    if self.next() != Some(Tok::RParen) { return Err(CalcError::InvalidSyntax); }
                                    Ok(v)
                                }
                                _ => Err(CalcError::InvalidSyntax),
                            }
                        }
                    }

                    pub fn evaluate(input: &str) -> Result<f64, CalcError> {
                        let toks = tokenize(input)?;
                        if toks.is_empty() { return Err(CalcError::InvalidSyntax); }
                        let mut p = Parser { toks, pos: 0 };
                        let r = p.expr()?;
                        if p.pos != p.toks.len() { return Err(CalcError::InvalidSyntax); }
                        Ok(r)
                    }

                    #[cfg(test)]
                    mod tests {
                        use super::*;

                        #[test]
                        fn precedence_and_parens() {
                            assert_eq!(evaluate("2 + 3 * 4"), Ok(14.0));
                            assert_eq!(evaluate("-(2 + 3) * 4"), Ok(-20.0));
                            assert_eq!(evaluate("10 / 0"), Err(CalcError::DivisionByZero));
                        }
                    }

                    """),
                    PlaygroundFile(name: "Cargo.toml", content: PlaygroundWorkspace.defaultCargoToml)
                ],
                activeFile: "main.rs",
                stdin: "2 + 3 * 4\n(2 + 3) * 4.5\n-(8 - 2) / 3\n10 / (5 - 5)\n",
                engine: .cargo
            )
        ),
        PlaygroundExperiment(
            id: "proj-bank",
            category: .projects,
            title: "Project: Banking system",
            summary: "Integer-cent accounts (`i64`), atomic transfers and ledger via `stdin`.",
            workspace: PlaygroundWorkspace(
                files: [
                    PlaygroundFile(name: "main.rs", content: """
                    use std::io::{self, BufRead};
                    use playground::{Bank, format_dollars};

                    fn main() {
                        let mut bank = Bank::new();
                        for line in io::stdin().lock().lines().map_while(Result::ok) {
                            let parts: Vec<&str> = line.split_whitespace().collect();
                            match parts.as_slice() {
                                ["open", name] => println!("open {name}: {}", bank.open(name)),
                                ["deposit", name, v] => {
                                    let c: i64 = v.parse().unwrap_or(0);
                                    println!("deposit {name}: {:?}", bank.deposit(name, c));
                                }
                                ["transfer", from, to, v] => {
                                    let c: i64 = v.parse().unwrap_or(0);
                                    println!("transfer {from}->{to}: {:?}", bank.transfer(from, to, c));
                                }
                                _ => {}
                            }
                        }
                        println!("--- Balances ---");
                        for (name, cents) in bank.balances() {
                            println!("{name:<10} {}", format_dollars(cents));
                        }
                        println!("--- Ledger ({} ops) ---", bank.history().len());
                        for item in bank.history() {
                            println!("  {item}");
                        }
                    }

                    """),
                    PlaygroundFile(name: "lib.rs", content: """
                    use std::collections::BTreeMap;

                    #[derive(Debug, PartialEq, Eq)]
                    pub enum BankError { InvalidAmount, AccountNotFound, InsufficientFunds, SameAccount }

                    pub struct Bank {
                        accounts: BTreeMap<String, i64>,
                        log: Vec<String>,
                    }

                    pub fn format_dollars(cents: i64) -> String {
                        format!("${}.{:02}", cents / 100, (cents % 100).abs())
                    }

                    impl Default for Bank {
                        fn default() -> Self { Self::new() }
                    }

                    impl Bank {
                        pub fn new() -> Self { Self { accounts: BTreeMap::new(), log: Vec::new() } }

                        pub fn open(&mut self, name: &str) -> bool {
                            let n = name.trim();
                            if n.is_empty() || self.accounts.contains_key(n) { return false; }
                            self.accounts.insert(n.to_string(), 0);
                            true
                        }

                        pub fn deposit(&mut self, account: &str, cents: i64) -> Result<i64, BankError> {
                            if cents <= 0 { return Err(BankError::InvalidAmount); }
                            let s = self.accounts.get_mut(account).ok_or(BankError::AccountNotFound)?;
                            *s += cents;
                            let next = *s;
                            self.log.push(format!("+{} into {account}", format_dollars(cents)));
                            Ok(next)
                        }

                        pub fn transfer(&mut self, from: &str, to: &str, cents: i64) -> Result<(), BankError> {
                            if cents <= 0 { return Err(BankError::InvalidAmount); }
                            if from == to { return Err(BankError::SameAccount); }
                            let source = self.accounts.get(from).copied().ok_or(BankError::AccountNotFound)?;
                            if !self.accounts.contains_key(to) { return Err(BankError::AccountNotFound); }
                            if source < cents { return Err(BankError::InsufficientFunds); }
                            *self.accounts.get_mut(from).unwrap() -= cents;
                            *self.accounts.get_mut(to).unwrap() += cents;
                            self.log.push(format!("{from} -> {to}: {}", format_dollars(cents)));
                            Ok(())
                        }

                        pub fn balances(&self) -> Vec<(&str, i64)> {
                            self.accounts.iter().map(|(k, &v)| (k.as_str(), v)).collect()
                        }

                        pub fn history(&self) -> &[String] { &self.log }
                    }

                    #[cfg(test)]
                    mod tests {
                        use super::*;

                        #[test]
                        fn atomic_transfer() {
                            let mut b = Bank::new();
                            b.open("Ana");
                            b.open("Bea");
                            b.deposit("Ana", 10_000).unwrap();
                            assert_eq!(b.transfer("Ana", "Ghost", 500), Err(BankError::AccountNotFound));
                            assert_eq!(b.transfer("Ana", "Bea", 3_500), Ok(()));
                            assert_eq!(b.balances(), vec![("Ana", 6_500), ("Bea", 3_500)]);
                        }
                    }

                    """),
                    PlaygroundFile(name: "Cargo.toml", content: PlaygroundWorkspace.defaultCargoToml)
                ],
                activeFile: "main.rs",
                stdin: "open Ana\nopen Bea\ndeposit Ana 15000\ntransfer Ana Bea 4250\ntransfer Ana Ghost 100\n",
                engine: .cargo
            )
        ),
        PlaygroundExperiment(
            id: "proj-text",
            category: .projects,
            title: "Project: Text analyzer",
            summary: "Counts lines, Unicode words and top frequencies from `stdin`.",
            workspace: PlaygroundWorkspace(
                files: [
                    PlaygroundFile(name: "main.rs", content: """
                    use std::io::{self, Read};

                    fn main() {
                        let mut text = String::new();
                        let _ = io::stdin().read_to_string(&mut text);
                        let report = playground::analyze(&text, 5);
                        println!("Lines : {}", report.lines);
                        println!("Words : {}", report.words);
                        println!("Chars : {}", report.chars);
                        println!("Top words:");
                        for (word, count) in report.top_words {
                            println!("  {word:<14} {count}");
                        }
                    }

                    """),
                    PlaygroundFile(name: "lib.rs", content: """
                    use std::collections::HashMap;

                    #[derive(Debug, PartialEq, Eq)]
                    pub struct TextReport {
                        pub lines: usize,
                        pub words: usize,
                        pub chars: usize,
                        pub top_words: Vec<(String, usize)>,
                    }

                    pub fn analyze(text: &str, top: usize) -> TextReport {
                        let mut freq: HashMap<String, usize> = HashMap::new();
                        let mut total = 0usize;
                        for raw in text.split_whitespace() {
                            let clean = raw.trim_matches(|c: char| !c.is_alphanumeric()).to_lowercase();
                            if !clean.is_empty() {
                                total += 1;
                                *freq.entry(clean).or_insert(0) += 1;
                            }
                        }
                        let mut ranking: Vec<_> = freq.into_iter().collect();
                        ranking.sort_by(|a, b| b.1.cmp(&a.1).then_with(|| a.0.cmp(&b.0)));
                        ranking.truncate(top);
                        TextReport {
                            lines: text.lines().count(),
                            words: total,
                            chars: text.chars().count(),
                            top_words: ranking,
                        }
                    }

                    #[cfg(test)]
                    mod tests {
                        use super::*;

                        #[test]
                        fn folds_unicode() {
                            let r = analyze("Café, café! Éclair.", 2);
                            assert_eq!(r.words, 3);
                            assert_eq!(r.top_words, vec![("café".into(), 2), ("éclair".into(), 1)]);
                        }
                    }

                    """),
                    PlaygroundFile(name: "Cargo.toml", content: PlaygroundWorkspace.defaultCargoToml)
                ],
                activeFile: "main.rs",
                stdin: "Rust delivers memory safety without a garbage collector.\nSafety and speed go together in Rust!\nClean café, clean code, clean Rust.\n",
                engine: .cargo
            )
        ),
        PlaygroundExperiment(
            id: "proj-tasks",
            category: .projects,
            title: "Project: Task manager",
            summary: "CRUD commands over `stdin` with round-trip text persistence.",
            workspace: PlaygroundWorkspace(
                files: [
                    PlaygroundFile(name: "main.rs", content: """
                    use std::io::{self, BufRead};
                    use playground::TaskBoard;

                    fn main() {
                        let mut board = TaskBoard::new();
                        for line in io::stdin().lock().lines().map_while(Result::ok) {
                            let line = line.trim();
                            if let Some(title) = line.strip_prefix("add ") {
                                if let Some(id) = board.add(title) {
                                    println!("created #{id}: {title}");
                                }
                            } else if let Some(raw) = line.strip_prefix("done ") {
                                if let Ok(id) = raw.trim().parse::<u32>() {
                                    println!("completed #{id}: {}", board.complete(id));
                                }
                            } else if let Some(raw) = line.strip_prefix("rm ") {
                                if let Ok(id) = raw.trim().parse::<u32>() {
                                    println!("removed #{id}: {}", board.remove(id));
                                }
                            }
                        }
                        let saved = board.export();
                        println!("--- Saved file ---\\n{saved}");
                        let reloaded = TaskBoard::import(&saved).unwrap();
                        println!("Pending after reload: {}", reloaded.pending().len());
                    }

                    """),
                    PlaygroundFile(name: "lib.rs", content: """
                    #[derive(Debug, Clone, PartialEq, Eq)]
                    pub struct Task { pub id: u32, pub done: bool, pub title: String }

                    #[derive(Debug, PartialEq, Eq)]
                    pub struct TaskBoard {
                        items: Vec<Task>,
                        next_id: u32,
                    }

                    impl Default for TaskBoard {
                        fn default() -> Self { Self::new() }
                    }

                    impl TaskBoard {
                        pub fn new() -> Self { Self { items: Vec::new(), next_id: 1 } }

                        pub fn add(&mut self, title: &str) -> Option<u32> {
                            let clean = title.replace('|', " ");
                            let clean = clean.trim();
                            if clean.is_empty() { return None; }
                            let id = self.next_id;
                            self.next_id += 1;
                            self.items.push(Task { id, done: false, title: clean.to_string() });
                            Some(id)
                        }

                        pub fn complete(&mut self, id: u32) -> bool {
                            if let Some(t) = self.items.iter_mut().find(|t| t.id == id) {
                                t.done = true;
                                true
                            } else {
                                false
                            }
                        }

                        pub fn remove(&mut self, id: u32) -> bool {
                            let before = self.items.len();
                            self.items.retain(|t| t.id != id);
                            self.items.len() != before
                        }

                        pub fn pending(&self) -> Vec<&Task> {
                            self.items.iter().filter(|t| !t.done).collect()
                        }

                        pub fn export(&self) -> String {
                            self.items.iter()
                                .map(|t| format!("{}|{}|{}", t.id, if t.done { "x" } else { " " }, t.title))
                                .collect::<Vec<_>>()
                                .join("\\n")
                        }

                        pub fn import(text: &str) -> Result<Self, usize> {
                            let mut items = Vec::new();
                            let mut max_id = 0u32;
                            for (i, line) in text.lines().enumerate() {
                                let n = i + 1;
                                if line.trim().is_empty() { continue; }
                                let p: Vec<&str> = line.splitn(3, '|').collect();
                                if p.len() != 3 { return Err(n); }
                                let id: u32 = p[0].trim().parse().map_err(|_| n)?;
                                if id == 0 || items.iter().any(|t: &Task| t.id == id) { return Err(n); }
                                let done = match p[1] { "x" => true, " " => false, _ => return Err(n) };
                                let title = p[2].trim();
                                if title.is_empty() { return Err(n); }
                                max_id = max_id.max(id);
                                items.push(Task { id, done, title: title.to_string() });
                            }
                            Ok(Self { items, next_id: max_id + 1 })
                        }
                    }

                    #[cfg(test)]
                    mod tests {
                        use super::*;

                        #[test]
                        fn round_trip() {
                            let mut q = TaskBoard::new();
                            let a = q.add("Write tests").unwrap();
                            q.add("Run clippy");
                            q.complete(a);
                            let reloaded = TaskBoard::import(&q.export()).unwrap();
                            assert_eq!(reloaded, q);
                            assert_eq!(reloaded.pending().len(), 1);
                        }
                    }

                    """),
                    PlaygroundFile(name: "Cargo.toml", content: PlaygroundWorkspace.defaultCargoToml)
                ],
                activeFile: "main.rs",
                stdin: "add Study ownership\nadd Build Cargo projects\nadd Review tests\ndone 1\nrm 2\nadd Explore macros\n",
                engine: .cargo
            )
        ),
        PlaygroundExperiment(
            id: "proj-parallel",
            category: .projects,
            title: "Project: Parallel file processor",
            summary: "Writes temp files, processes batches on worker threads and merges stats.",
            workspace: PlaygroundWorkspace(
                files: [
                    PlaygroundFile(name: "main.rs", content: """
                    use std::fs;
                    use std::path::PathBuf;

                    fn main() {
                        let base = std::env::temp_dir().join(format!("learnrust-par-{}", std::process::id()));
                        let _ = fs::create_dir_all(&base);
                        let samples = [
                            ("alpha.txt", "fast safe rust\\nsecond line"),
                            ("beta.txt", "threads channels mutex arc"),
                            ("gamma.txt", "one\\ntwo\\nthree\\nfour"),
                            ("delta.txt", "parallel processing with join"),
                        ];
                        let mut paths: Vec<PathBuf> = Vec::new();
                        for (name, body) in samples {
                            let p = base.join(name);
                            fs::write(&p, body).unwrap();
                            paths.push(p);
                        }
                        let stats = playground::process_files(paths, 2);
                        for s in &stats {
                            println!("{:<10} lines={:<2} words={:<2} bytes={}", s.name, s.lines, s.words, s.bytes);
                        }
                        let total_words: usize = stats.iter().map(|s| s.words).sum();
                        println!("Total words: {total_words}");
                        let _ = fs::remove_dir_all(&base);
                    }

                    """),
                    PlaygroundFile(name: "lib.rs", content: """
                    use std::fs;
                    use std::path::PathBuf;
                    use std::thread;

                    #[derive(Debug, Clone, PartialEq, Eq)]
                    pub struct FileStats {
                        pub name: String,
                        pub lines: usize,
                        pub words: usize,
                        pub bytes: usize,
                    }

                    pub fn process_files(paths: Vec<PathBuf>, workers: usize) -> Vec<FileStats> {
                        if paths.is_empty() { return Vec::new(); }
                        let n = workers.max(1).min(paths.len());
                        let size = paths.len().div_ceil(n);
                        let mut iter = paths.into_iter();
                        let mut handles = Vec::new();
                        while handles.len() < n {
                            let batch: Vec<PathBuf> = iter.by_ref().take(size).collect();
                            if batch.is_empty() { break; }
                            handles.push(thread::spawn(move || {
                                batch.into_iter().filter_map(|p| {
                                    let text = fs::read_to_string(&p).ok()?;
                                    let name = p.file_name()?.to_string_lossy().into_owned();
                                    Some(FileStats {
                                        name,
                                        lines: text.lines().count(),
                                        words: text.split_whitespace().count(),
                                        bytes: text.len(),
                                    })
                                }).collect::<Vec<_>>()
                            }));
                        }
                        let mut all: Vec<_> = handles.into_iter().flat_map(|h| h.join().unwrap()).collect();
                        all.sort_by(|a, b| a.name.cmp(&b.name));
                        all
                    }

                    #[cfg(test)]
                    mod tests {
                        use super::*;

                        #[test]
                        fn processes_and_sorts() {
                            let dir = std::env::temp_dir().join(format!("learnrust-test-{}", std::process::id()));
                            fs::create_dir_all(&dir).unwrap();
                            let a = dir.join("z.txt");
                            let b = dir.join("a.txt");
                            fs::write(&a, "one two\\nthree").unwrap();
                            fs::write(&b, "four").unwrap();
                            let res = process_files(vec![a, b], 2);
                            let _ = fs::remove_dir_all(&dir);
                            assert_eq!(res.len(), 2);
                            assert_eq!(res[0].name, "a.txt");
                            assert_eq!(res[1].words, 3);
                        }
                    }

                    """),
                    PlaygroundFile(name: "Cargo.toml", content: PlaygroundWorkspace.defaultCargoToml)
                ],
                activeFile: "main.rs",
                engine: .cargo
            )
        ),
    ]
}
