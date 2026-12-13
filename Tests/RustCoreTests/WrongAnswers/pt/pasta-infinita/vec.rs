// Usa um Vec, que também quebra a recursão, mas não é o que os testes constroem.
struct Pasta {
    nome: String,
    dentro: Vec<Pasta>,
}

fn caminho(pasta: &Pasta) -> String {
    match pasta.dentro.first() {
        Some(sub) => format!("{}/{}", pasta.nome, caminho(sub)),
        None => pasta.nome.clone(),
    }
}

fn main() {}
