fn registrar(placar: &mut String, evento: &str) {
    placar.push_str(" | ");
    placar.push_str(evento);
}

fn jogo() -> String {
    let mut placar = String::from("0 x 0");
    let segundo_tempo = &mut placar;
    registrar(segundo_tempo, "1 x 1");
    placar
}

fn main() {}
