fn contar_palavras(texto: &String) -> usize {
    texto.split_whitespace().count()
}

fn maior_palavra(texto: &String) -> String {
    let mut maior = String::new();
    for palavra in texto.split_whitespace() {
        if palavra.len() > maior.len() {
            maior = palavra.to_string();
        }
    }
    maior
}

fn resumo(texto: &String) -> String {
    let copia = texto.clone();
    let palavras = contar_palavras(&copia);
    let maior = maior_palavra(texto);
    format!("{palavras} palavras, a maior é \"{maior}\" em \"{texto}\"")
}

fn main() {}
