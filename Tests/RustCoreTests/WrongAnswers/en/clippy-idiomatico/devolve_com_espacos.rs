// Uses trim only for the check and returns the text with its spaces.
fn first_non_empty(items: &[String]) -> Option<&str> {
    items.iter().map(String::as_str).find(|s| !s.trim().is_empty())
}

fn main() {}
