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
        let limpo = titulo.replace('|', " ");
        let limpo = limpo.trim();
        if limpo.is_empty() { return None; }
        let id = self.proximo_id;
        self.proximo_id += 1;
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
        let before = self.itens.len();
        self.itens.retain(|t| t.id != id);
        self.itens.len() != before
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
        let mut items = Vec::new();
        let mut max_id = 0u32;
        for (idx, line) in texto.lines().enumerate() {
            let line_no = idx + 1;
            if line.trim().is_empty() { continue; }
            let parts: Vec<&str> = line.splitn(3, '|').collect();
            if parts.len() != 3 { return Err(line_no); }
            let id: u32 = parts[0].trim().parse().map_err(|_| line_no)?;
            if id == 0 || items.iter().any(|t: &Tarefa| t.id == id) {
                return Err(line_no);
            }
            let done = match parts[1] {
                "x" => true,
                " " => false,
                _ => return Err(line_no),
            };
            let title = parts[2].trim();
            if title.is_empty() { return Err(line_no); }
            if id > max_id { max_id = id; }
            items.push(Tarefa { id, feita: done, titulo: title.to_string() });
        }
        Ok(Self { itens: items, proximo_id: max_id + 1 })
    }
}

fn main() {
    let mut q = QuadroTarefas::new();
    q.adicionar("Aprender Rust");
    println!("{}", q.exportar());
}
