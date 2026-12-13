#[derive(Debug, Clone, PartialEq, Eq)]
struct Tarefa { id: u32, feita: bool, titulo: String }
#[derive(Debug, PartialEq, Eq)]
struct QuadroTarefas { itens: Vec<Tarefa>, proximo_id: u32 }
impl QuadroTarefas {
    fn new() -> Self { Self { itens: Vec::new(), proximo_id: 1 } }
    fn adicionar(&mut self, t: &str) -> Option<u32> {
        let s = t.replace('|', " "); let s = s.trim(); if s.is_empty() { return None; }
        let id = self.itens.len() as u32 + 1;
        self.itens.push(Tarefa { id, feita: false, titulo: s.into() });
        Some(id)
    }
    fn concluir(&mut self, id: u32) -> bool { if let Some(t) = self.itens.iter_mut().find(|t| t.id == id) { t.feita = true; true } else { false } }
    fn remover(&mut self, id: u32) -> bool { let n = self.itens.len(); self.itens.retain(|t| t.id != id); self.itens.len() != n }
    fn pendentes(&self) -> Vec<&Tarefa> { self.itens.iter().filter(|t| !t.feita).collect() }
    fn exportar(&self) -> String { String::new() }
    fn importar(_: &str) -> Result<Self, usize> { Ok(Self::new()) }
}
