#[derive(Debug, Clone, PartialEq, Eq)]
struct Task { id: u32, done: bool, title: String }
#[derive(Debug, PartialEq, Eq)]
struct TaskBoard { items: Vec<Task>, next_id: u32 }
impl TaskBoard {
    fn new() -> Self { Self { items: Vec::new(), next_id: 1 } }
    fn add(&mut self, t: &str) -> Option<u32> {
        let s = t.replace('|', " "); let s = s.trim(); if s.is_empty() { return None; }
        let id = self.items.len() as u32 + 1;
        self.items.push(Task { id, done: false, title: s.into() });
        Some(id)
    }
    fn complete(&mut self, id: u32) -> bool { if let Some(t) = self.items.iter_mut().find(|t| t.id == id) { t.done = true; true } else { false } }
    fn remove(&mut self, id: u32) -> bool { let n = self.items.len(); self.items.retain(|t| t.id != id); self.items.len() != n }
    fn pending(&self) -> Vec<&Task> { self.items.iter().filter(|t| !t.done).collect() }
    fn export(&self) -> String { String::new() }
    fn import(_: &str) -> Result<Self, usize> { Ok(Self::new()) }
}
