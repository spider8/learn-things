// Muda o main em vez das assinaturas: os testes continuam sem compilar.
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
    println!("{}", iniciais(&"Grace Hopper".to_string()));
    println!("{}", quantas_palavras(&"um dois".to_string()));
}
