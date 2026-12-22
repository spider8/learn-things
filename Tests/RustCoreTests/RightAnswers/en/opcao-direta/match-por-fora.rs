// The match returns just the grade, and None leaves earlier through the ?.
fn bonus(n: Option<u8>) -> Option<u8> {
    let total = match n? {
        x => x.saturating_add(2),
    };
    Some(total.min(10))
}

fn main() {}
