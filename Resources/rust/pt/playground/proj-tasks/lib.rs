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
        let limpo = titulo.replace(['|', '\n', '\r'], " ");
        let limpo = limpo.trim();
        if limpo.is_empty() { return None; }
        let id = self.proximo_id;
        self.proximo_id = id.checked_add(1)?;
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
            .join("\n")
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
            if id == 0 || id == u32::MAX || itens.iter().any(|t: &Tarefa| t.id == id) { return Err(n); }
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
        q.adicionar("Rodar clippy\ne corrigir");
        q.concluir(a);
        let reloaded = QuadroTarefas::importar(&q.exportar()).unwrap();
        assert_eq!(reloaded, q);
        assert_eq!(reloaded.pendentes().len(), 1);
    }
}
