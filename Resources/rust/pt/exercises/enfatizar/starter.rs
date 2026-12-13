// Faça compilar: a posse do texto precisa voltar de cada chamada.

fn enfatizar(mut texto: String) -> String {
    texto.push('!');
    texto
}

fn enfatizar_duas_vezes(texto: String) -> String {
    enfatizar(texto);
    enfatizar(texto)
}

fn main() {
    println!("{}", enfatizar_duas_vezes(String::from("uau")));
}
