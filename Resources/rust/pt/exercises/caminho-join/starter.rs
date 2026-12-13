use std::path::Path;

fn main() {
    let base = Path::new("/var/log");
    let full = base.join("/etc/hosts");
    println!("{}", full.display());
}
