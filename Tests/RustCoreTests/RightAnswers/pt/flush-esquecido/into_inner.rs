use std::io::{self, BufWriter, Write};

fn report(lines: &[&str]) -> io::Result<Vec<u8>> {
    let mut output = BufWriter::new(Vec::new());
    for line in lines {
        writeln!(output, "{line}")?;
    }
    Ok(output.into_inner()?)
}

fn main() -> io::Result<()> {
    let bytes = report(&["tema=escuro", "fonte=14"])?;
    print!("{}", String::from_utf8_lossy(&bytes));
    Ok(())
}
