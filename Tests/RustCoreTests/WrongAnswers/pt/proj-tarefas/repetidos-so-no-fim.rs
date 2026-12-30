// Procura os repetidos depois de ler tudo: um erro de uma linha de baixo sai antes.
#[derive(Debug, Clone, PartialEq, Eq)]
struct Tarefa {
    id: u32,
    feita: bool,
    titulo: String,
}

#[derive(Debug, PartialEq, Eq)]
struct QuadroTarefas {
    itens: Vec<Tarefa>,
    proximo_id: u32,
}

impl QuadroTarefas {
    fn new() -> Self {
        Self { itens: Vec::new(), proximo_id: 1 }
    }

    fn adicionar(&mut self, titulo: &str) -> Option<u32> {
        let limpo = titulo.replace(['|', '\n', '\r'], " ");
        let limpo = limpo.trim();
        if limpo.is_empty() { return None; }
        let id = self.proximo_id;
        self.proximo_id = id.checked_add(1)?;
        self.itens.push(Tarefa { id, feita: false, titulo: limpo.to_string() });
        Some(id)
    }

    fn concluir(&mut self, id: u32) -> bool {
        if let Some(t) = self.itens.iter_mut().find(|t| t.id == id) {
            t.feita = true;
            true
        } else {
            false
        }
    }

    fn remover(&mut self, id: u32) -> bool {
        let antes = self.itens.len();
        self.itens.retain(|t| t.id != id);
        self.itens.len() != antes
    }

    fn pendentes(&self) -> Vec<&Tarefa> {
        self.itens.iter().filter(|t| !t.feita).collect()
    }

    fn exportar(&self) -> String {
        self.itens.iter()
            .map(|t| format!("{}|{}|{}", t.id, if t.feita { "x" } else { " " }, t.titulo))
            .collect::<Vec<_>>()
            .join("\n")
    }

    fn importar(texto: &str) -> Result<Self, usize> {
        let mut itens = Vec::new();
        let mut max_id = 0u32;
        let mut linhas = Vec::new();
        for (i, linha) in texto.lines().enumerate() {
            let numero = i + 1;
            if linha.trim().is_empty() { continue; }
            let partes: Vec<&str> = linha.splitn(3, '|').collect();
            if partes.len() != 3 { return Err(numero); }
            let id: u32 = partes[0].trim().parse().map_err(|_| numero)?;
            if id == 0 || id == u32::MAX {
                return Err(numero);
            }
            let feita = match partes[1] {
                "x" => true,
                " " => false,
                _ => return Err(numero),
            };
            let titulo = partes[2].trim();
            if titulo.is_empty() { return Err(numero); }
            max_id = max_id.max(id);
            linhas.push((id, numero));
            itens.push(Tarefa { id, feita, titulo: titulo.to_string() });
        }
        for (i, (id, numero)) in linhas.iter().enumerate() {
            if linhas[..i].iter().any(|(outro, _)| outro == id) { return Err(*numero); }
        }
        Ok(Self { itens, proximo_id: max_id + 1 })
    }
}

fn main() {
    let mut q = QuadroTarefas::new();
    q.adicionar("Aprender Rust");
    println!("{}", q.exportar());
}
