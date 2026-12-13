struct Frase<'a> {
    texto: &'a str,
}

impl<'a> Frase<'a> {
    fn nova(texto: &'a str) -> Frase<'a> {
        Frase { texto }
    }

    // split(' ') deixa pedaços vazios onde há espaços seguidos.
    fn primeira_palavra(&self) -> &'a str {
        self.texto.split(' ').next().unwrap_or("")
    }

    fn ultima_palavra(&self) -> &'a str {
        self.texto.split(' ').last().unwrap_or("")
    }

    fn palavra_mais_longa(&self) -> &'a str {
        let mut maior = "";
        for palavra in self.texto.split(' ') {
            if palavra.chars().count() > maior.chars().count() {
                maior = palavra;
            }
        }
        maior
    }
}

fn main() {}
