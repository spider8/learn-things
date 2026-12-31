// Só tira o texto vazio: o que tem só espaços fica.
fn clean(v: &mut Vec<String>) {
    v.retain(|s| !s.is_empty());
}

fn main() {}
