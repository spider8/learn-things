fn enfatizar(mut texto: String) -> String {
    texto.push('!');
    texto
}

// A mesma variável recebe a posse de volta duas vezes.
fn enfatizar_duas_vezes(mut texto: String) -> String {
    texto = enfatizar(texto);
    texto = enfatizar(texto);
    return texto;
}

fn main() {}
