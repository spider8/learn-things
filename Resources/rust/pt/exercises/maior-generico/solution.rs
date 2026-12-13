fn maior<T: PartialOrd>(lista: &[T]) -> Option<&T> {
    let mut resposta = lista.first()?;
    for item in lista {
        if item > resposta {
            resposta = item;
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

fn main() {
    println!("{:?} {:?}", maior(&[3, 9, 2]), menor(&[3, 9, 2]));
    println!("{:?} {:?}", maior(&["pera", "uva"]), menor::<f64>(&[]));
}
