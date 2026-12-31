use std::time::Instant;

fn main() {
    let lines: Vec<String> = (0..50_000).map(|i| format!("estacao_{i}:{}", i * 3)).collect();

    let t1 = Instant::now();
    let mut total1 = 0usize;
    for l in &lines {
        let copy = l.clone();
        if let Some((name, _)) = copy.split_once(':') {
            total1 += name.len();
        }
    }
    let d1 = t1.elapsed();

    let t2 = Instant::now();
    let mut total2 = 0usize;
    for l in &lines {
        if let Some((name, _)) = l.split_once(':') {
            total2 += name.len();
        }
    }
    let d2 = t2.elapsed();

    assert_eq!(total1, total2);
    println!("Clonando cada linha : {d1:>10?} (total = {total1})");
    println!("Emprestando &str    : {d2:>10?} (total = {total2})");
}
