// Certo, e curto, mas sem o match que o exercício treina.
fn bonus(n: Option<u8>) -> Option<u8> {
    n.map(|x| x.saturating_add(2).min(10))
}

fn main() {}
