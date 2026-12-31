use std::time::Instant;

fn main() {
    let data: Vec<u64> = (1..=300_000).collect();

    let t1 = Instant::now();
    let evens: Vec<u64> = data.iter().copied().filter(|x| x % 2 == 0).collect();
    let squares: Vec<u64> = evens.iter().map(|x| x * x).collect();
    let sum1: u64 = squares.iter().sum();
    let d1 = t1.elapsed();

    let t2 = Instant::now();
    let sum2: u64 = data.iter().copied().filter(|x| x % 2 == 0).map(|x| x * x).sum();
    let d2 = t2.elapsed();

    assert_eq!(sum1, sum2);
    println!("Com 2 collect() intermediários: {d1:>10?} (soma = {sum1})");
    println!("Iterador encadeado direto     : {d2:>10?} (soma = {sum2})");
}
