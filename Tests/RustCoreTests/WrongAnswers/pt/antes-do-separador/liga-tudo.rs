// Muda o main em vez da assinatura: o teste com separador temporário não compila.
fn antes_de<'a>(texto: &'a str, separador: &'a str) -> &'a str {
    match texto.find(separador) {
        Some(i) => &texto[..i],
        None => texto,
    }
}

fn main() {
    let linha = String::from("cidade=Recife");
    let separador = String::from("=");
    println!("{}", antes_de(&linha, &separador));
}
