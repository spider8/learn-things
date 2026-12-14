use std::time::Instant;

fn main() {
    let dados: Vec<u64> = (1..=300_000).collect();

    let t1 = Instant::now();
    let pares: Vec<u64> = dados.iter().copied().filter(|x| x % 2 == 0).collect();
    let quadrados: Vec<u64> = pares.iter().map(|x| x * x).collect();
    let soma1: u64 = quadrados.iter().sum();
    let d1 = t1.elapsed();

    let t2 = Instant::now();
    let soma2: u64 = dados.iter().copied().filter(|x| x % 2 == 0).map(|x| x * x).sum();
    let d2 = t2.elapsed();

    assert_eq!(soma1, soma2);
    println!("Com 2 collect() intermediários: {d1:>10?} (soma = {soma1})");
    println!("Iterador encadeado direto     : {d2:>10?} (soma = {soma2})");
}
