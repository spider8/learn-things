// Faça compilar sem mudar o main: a assinatura liga o separador ao resultado
// sem necessidade.

fn antes_de<'a>(texto: &'a str, separador: &'a str) -> &'a str {
    match texto.find(separador) {
        Some(i) => &texto[..i],
        None => texto,
    }
}

fn main() {
    let linha = String::from("cidade=Recife");
    let chave;
    {
        let separador = String::from("=");
        chave = antes_de(&linha, &separador);
    }
    println!("{chave}");
}
