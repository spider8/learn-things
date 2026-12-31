use std::io::{self, BufRead};
use playground::TaskBoard;

fn main() {
    let mut board = TaskBoard::new();
    for line in io::stdin().lock().lines().map_while(Result::ok) {
        let line = line.trim();
        if let Some(title) = line.strip_prefix("add ") {
            if let Some(id) = board.add(title) {
                println!("criada #{id}: {title}");
            }
        } else if let Some(raw) = line.strip_prefix("done ") {
            if let Ok(id) = raw.trim().parse::<u32>() {
                println!("concluída #{id}: {}", board.complete(id));
            }
        } else if let Some(raw) = line.strip_prefix("rm ") {
            if let Ok(id) = raw.trim().parse::<u32>() {
                println!("removida #{id}: {}", board.remove(id));
            }
        }
    }
    let saved = board.export();
    println!("--- Texto exportado ---\n{saved}");
    let reloaded = TaskBoard::import(&saved).unwrap();
    println!("Pendentes após recarregar: {}", reloaded.pending().len());
}
