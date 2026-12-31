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
        let clean = title.replace(['|', '\n', '\r'], " ");
        let clean = clean.trim();
        if clean.is_empty() { return None; }
        let id = self.next_id;
        self.next_id = id.checked_add(1)?;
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
            .join("\n")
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
            if id == 0 || id == u32::MAX || items.iter().any(|t: &Task| t.id == id) { return Err(n); }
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
        let a = q.add("Escrever testes").unwrap();
        q.add("Rodar clippy\ne corrigir");
        q.complete(a);
        let reloaded = TaskBoard::import(&q.export()).unwrap();
        assert_eq!(reloaded, q);
        assert_eq!(reloaded.pending().len(), 1);
    }
}
