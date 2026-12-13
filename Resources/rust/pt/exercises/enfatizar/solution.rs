fn enfatizar(mut texto: String) -> String {
    texto.push('!');
    texto
}

fn enfatizar_duas_vezes(texto: String) -> String {
    let texto = enfatizar(texto);
    enfatizar(texto)
}

fn main() {
    println!("{}", enfatizar_duas_vezes(String::from("uau")));
}
