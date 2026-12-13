// Compara cada item com o anterior em vez de com o maior até ali.
fn maior<T: PartialOrd>(lista: &[T]) -> Option<&T> {
    let mut resposta = lista.first()?;
    for par in lista.windows(2) {
        if par[1] > par[0] {
            resposta = &par[1];
        }
    }
    Some(resposta)
}

fn menor<T: PartialOrd>(lista: &[T]) -> Option<&T> {
    let mut resposta = lista.first()?;
    for item in lista {
        if item < resposta {
            resposta = item;
        }
    }
    Some(resposta)
}

fn main() {}
