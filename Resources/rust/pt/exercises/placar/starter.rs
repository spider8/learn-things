// Faça compilar: os dois registros devem aparecer no placar, na ordem.

fn registrar(placar: &mut String, evento: &str) {
    placar.push_str(" | ");
    placar.push_str(evento);
}

fn jogo() -> String {
    let mut placar = String::from("0 x 0");
    let primeiro_tempo = &mut placar;
    let segundo_tempo = &mut placar;
    registrar(primeiro_tempo, "1 x 0");
    registrar(segundo_tempo, "1 x 1");
    placar
}

fn main() {
    println!("{}", jogo());
}
