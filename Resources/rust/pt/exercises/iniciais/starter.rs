// Faça compilar: as funções devem aceitar tanto String quanto texto entre aspas.

fn iniciais(nome: &String) -> String {
    let mut resultado = String::new();
    for palavra in nome.split_whitespace() {
        for letra in palavra.chars().take(1) {
            resultado.push(letra);
        }
    }
    resultado
}

fn quantas_palavras(texto: &String) -> usize {
    texto.split_whitespace().count()
}

fn main() {
    let autora = String::from("Ada King Lovelace");
    println!("{}", iniciais(&autora));
    println!("{}", iniciais("Grace Brewster Hopper"));
    println!("{}", quantas_palavras("um dois três"));
}
