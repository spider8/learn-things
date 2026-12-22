// O match devolve só a nota, e o None sai antes pelo ?.
fn bonus(n: Option<u8>) -> Option<u8> {
    let total = match n? {
        x => x.saturating_add(2),
    };
    Some(total.min(10))
}

fn main() {}
