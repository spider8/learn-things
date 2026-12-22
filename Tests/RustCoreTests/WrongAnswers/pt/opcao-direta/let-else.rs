// Um padrão sem match: o caso None sai por fora.
fn bonus(n: Option<u8>) -> Option<u8> {
    let Some(x) = n else { return None };
    Some(x.saturating_add(2).min(10))
}

fn main() {}
