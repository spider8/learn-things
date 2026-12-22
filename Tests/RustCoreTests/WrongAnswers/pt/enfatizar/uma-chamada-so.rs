fn enfatizar(mut texto: String) -> String {
    texto.push('!');
    texto
}

// Chama enfatizar uma vez e escreve o segundo ponto à mão.
fn enfatizar_duas_vezes(texto: String) -> String {
    enfatizar(texto) + "!"
}

fn main() {}
