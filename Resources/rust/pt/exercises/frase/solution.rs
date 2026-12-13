struct Frase<'a> {
    texto: &'a str,
}

impl<'a> Frase<'a> {
    fn nova(texto: &'a str) -> Frase<'a> {
        Frase { texto }
    }

    fn primeira_palavra(&self) -> &'a str {
        self.texto.split_whitespace().next().unwrap_or("")
    }

    fn ultima_palavra(&self) -> &'a str {
        self.texto.split_whitespace().last().unwrap_or("")
    }

    fn palavra_mais_longa(&self) -> &'a str {
        let mut maior = "";
        for palavra in self.texto.split_whitespace() {
            if palavra.chars().count() > maior.chars().count() {
                maior = palavra;
            }
        }
        maior
    }
}

fn main() {
    let texto = String::from("quem tem pressa come cru");
    let f = Frase::nova(&texto);
    println!("{} | {} | {}", f.primeira_palavra(), f.ultima_palavra(), f.palavra_mais_longa());
}
