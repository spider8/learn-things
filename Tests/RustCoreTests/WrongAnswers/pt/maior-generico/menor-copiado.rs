fn maior<T: PartialOrd>(lista: &[T]) -> Option<&T> {
    let mut resposta = lista.first()?;
    for item in lista {
        if item > resposta {
            resposta = item;
        }
    }
    Some(resposta)
}

// Copiou o maior e esqueceu de virar a comparação.
fn menor<T: PartialOrd>(lista: &[T]) -> Option<&T> {
    maior(lista)
}

fn main() {}
