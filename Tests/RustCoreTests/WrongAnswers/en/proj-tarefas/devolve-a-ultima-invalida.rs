// Keeps the invalid line and reads on: the one below takes the place of the first.
#[derive(Debug, Clone, PartialEq, Eq)]
struct Task {
    id: u32,
    done: bool,
    title: String,
}

#[derive(Debug, PartialEq, Eq)]
struct TaskBoard {
    items: Vec<Task>,
    next_id: u32,
}

impl TaskBoard {
    fn new() -> Self {
        Self { items: Vec::new(), next_id: 1 }
    }

    fn add(&mut self, title: &str) -> Option<u32> {
        let clean = title.replace(['|', '\n', '\r'], " ");
        let clean = clean.trim();
        if clean.is_empty() { return None; }
        let id = self.next_id;
        self.next_id = id.checked_add(1)?;
        self.items.push(Task { id, done: false, title: clean.to_string() });
        Some(id)
    }

    fn complete(&mut self, id: u32) -> bool {
        if let Some(t) = self.items.iter_mut().find(|t| t.id == id) {
            t.done = true;
            true
        } else {
            false
        }
    }

    fn remove(&mut self, id: u32) -> bool {
        let before = self.items.len();
        self.items.retain(|t| t.id != id);
        self.items.len() != before
    }

    fn pending(&self) -> Vec<&Task> {
        self.items.iter().filter(|t| !t.done).collect()
    }

    fn export(&self) -> String {
        self.items.iter()
            .map(|t| format!("{}|{}|{}", t.id, if t.done { "x" } else { " " }, t.title))
            .collect::<Vec<_>>()
            .join("\n")
    }

    fn import(text: &str) -> Result<Self, usize> {
        let mut items = Vec::new();
        let mut max_id = 0u32;
        let mut bad = None;
        for (idx, line) in text.lines().enumerate() {
            let line_no = idx + 1;
            if line.trim().is_empty() { continue; }
            let parts: Vec<&str> = line.splitn(3, '|').collect();
            if parts.len() != 3 { bad = Some(line_no); continue; }
            let Ok(id) = parts[0].trim().parse::<u32>() else { bad = Some(line_no); continue; };
            if id == 0 || id == u32::MAX || items.iter().any(|t: &Task| t.id == id) {
                bad = Some(line_no); continue;
            }
            let done = match parts[1] {
                "x" => true,
                " " => false,
                _ => { bad = Some(line_no); continue; }
            };
            let title = parts[2].trim();
            if title.is_empty() { bad = Some(line_no); continue; }
            max_id = max_id.max(id);
            items.push(Task { id, done, title: title.to_string() });
        }
        if let Some(line_no) = bad { return Err(line_no); }
        Ok(Self { items, next_id: max_id + 1 })
    }
}

fn main() {
    let mut q = TaskBoard::new();
    q.add("Learn Rust");
    println!("{}", q.export());
}
