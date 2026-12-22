fn enfatizar(mut texto: String) -> String {
    texto.push('!');
    texto
}

// O retorno de uma chamada entra direto na outra.
fn enfatizar_duas_vezes(texto: String) -> String {
    enfatizar(enfatizar(texto))
}

fn main() {}
