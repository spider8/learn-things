fn limpar(v: &mut Vec<String>) {
    let mut saida = Vec::new();
    saida.extend(v.drain(..).filter(|s| !s.trim().is_empty()));
    *v = saida;
}

fn main() {}
