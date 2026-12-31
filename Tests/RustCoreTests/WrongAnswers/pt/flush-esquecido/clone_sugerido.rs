use std::io::{self, BufWriter, Write};

fn report(lines: &[&str]) -> io::Result<Vec<u8>> {
    let target: Vec<u8> = Vec::new();
    let mut output = BufWriter::new(target.clone());
    for line in lines {
        writeln!(output, "{line}")?;
    }
    output.flush()?;
    Ok(target)
}

fn main() -> io::Result<()> {
    let bytes = report(&["theme=escuro", "font=14"])?;
    print!("{}", String::from_utf8_lossy(&bytes));
    Ok(())
}
