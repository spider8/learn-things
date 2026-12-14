mod estatisticas;

fn main() {
    let notas = [7.5, 9.0, 8.5, 10.0, 6.0];
    println!("Notas  : {notas:?}");
    println!("Média  : {:.2}", estatisticas::media(&notas).unwrap_or(0.0));
    println!("Extremos: {:?}", estatisticas::extremos(&notas));
}
