// Só tira o texto vazio: o que tem só espaços fica.
fn limpar(v: &mut Vec<String>) {
    v.retain(|s| !s.is_empty());
}

fn main() {}
