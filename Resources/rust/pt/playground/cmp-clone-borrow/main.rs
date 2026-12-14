use std::time::Instant;

fn main() {
    let linhas: Vec<String> = (0..50_000).map(|i| format!("estacao_{i}:{}", i * 3)).collect();

    let t1 = Instant::now();
    let mut total1 = 0usize;
    for l in &linhas {
        let copia = l.clone();
        if let Some((nome, _)) = copia.split_once(':') {
            total1 += nome.len();
        }
    }
    let d1 = t1.elapsed();

    let t2 = Instant::now();
    let mut total2 = 0usize;
    for l in &linhas {
        if let Some((nome, _)) = l.split_once(':') {
            total2 += nome.len();
        }
    }
    let d2 = t2.elapsed();

    assert_eq!(total1, total2);
    println!("Clonando cada linha : {d1:>10?} (total = {total1})");
    println!("Emprestando &str    : {d2:>10?} (total = {total2})");
}
