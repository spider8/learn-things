use std::io::{self, Write};

fn report(lines: &[&str]) -> io::Result<Vec<u8>> {
    let mut target = Vec::new();
    for line in lines {
        writeln!(target, "{line}")?;
    }
    target.flush()?;
    Ok(target)
}

fn main() -> io::Result<()> {
    let bytes = report(&["theme=escuro", "font=14"])?;
    print!("{}", String::from_utf8_lossy(&bytes));
    Ok(())
}
