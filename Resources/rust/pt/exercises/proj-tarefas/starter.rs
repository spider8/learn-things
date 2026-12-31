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

    fn add(&mut self, _title: &str) -> Option<u32> { None }
    fn complete(&mut self, _id: u32) -> bool { false }
    fn remove(&mut self, _id: u32) -> bool { false }
    fn pending(&self) -> Vec<&Task> { Vec::new() }
    fn export(&self) -> String { String::new() }
    fn import(_text: &str) -> Result<Self, usize> { Ok(Self::new()) }
}

fn main() {
    let mut q = TaskBoard::new();
    q.add("Aprender Rust");
    println!("{}", q.export());
}
