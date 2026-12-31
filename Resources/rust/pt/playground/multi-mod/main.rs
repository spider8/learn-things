mod stats;

fn main() {
    let scores = [7.5, 9.0, 8.5, 10.0, 6.0];
    println!("Notas  : {scores:?}");
    println!("Média  : {:.2}", stats::mean(&scores).unwrap_or(0.0));
    println!("Extremos: {:?}", stats::bounds(&scores));
}
