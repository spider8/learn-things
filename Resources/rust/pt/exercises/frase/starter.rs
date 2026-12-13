// Implemente os métodos. Nenhum copia texto: todos devolvem pedaços da frase.

struct Frase<'a> {
    texto: &'a str,
}

impl<'a> Frase<'a> {
    fn nova(texto: &'a str) -> Frase<'a> {
        Frase { texto }
    }

    fn primeira_palavra(&self) -> &'a str {
        ""
    }

    fn ultima_palavra(&self) -> &'a str {
        ""
    }

    fn palavra_mais_longa(&self) -> &'a str {
        ""
    }
}

fn main() {
    let texto = String::from("quem tem pressa come cru");
    let f = Frase::nova(&texto);
    println!("{} | {} | {}", f.primeira_palavra(), f.ultima_palavra(), f.palavra_mais_longa());
}
