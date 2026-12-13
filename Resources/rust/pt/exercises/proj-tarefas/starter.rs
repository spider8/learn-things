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

    fn adicionar(&mut self, _titulo: &str) -> Option<u32> { None }
    fn concluir(&mut self, _id: u32) -> bool { false }
    fn remover(&mut self, _id: u32) -> bool { false }
    fn pendentes(&self) -> Vec<&Tarefa> { Vec::new() }
    fn exportar(&self) -> String { String::new() }
    fn importar(_texto: &str) -> Result<Self, usize> { Ok(Self::new()) }
}

fn main() {
    let mut q = QuadroTarefas::new();
    q.adicionar("Aprender Rust");
    println!("{}", q.exportar());
}
