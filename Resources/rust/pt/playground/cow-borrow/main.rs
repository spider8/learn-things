use std::borrow::Cow;

fn limpar_espacos(texto: &str) -> Cow<'_, str> {
    if texto.contains("  ") {
        let limpo = texto.split_whitespace().collect::<Vec<_>>().join(" ");
        Cow::Owned(limpo)
    } else {
        Cow::Borrowed(texto)
    }
}

fn main() {
    for entrada in ["Rust sem cópia", "Rust   com   espaços"] {
        let res = limpar_espacos(entrada);
        let modo = match &res {
            Cow::Borrowed(_) => "emprestado (0 alocações)",
            Cow::Owned(_) => "alocado (nova String)",
        };
        println!("{entrada:?} => {res:?} [{modo}]");
    }
}
