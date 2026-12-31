use std::io::{self, BufWriter, Write};

fn report(lines: &[&str]) -> io::Result<Vec<u8>> {
    let mut target = Vec::new();
    {
        let mut output = BufWriter::new(&mut target);
        for line in lines {
            writeln!(output, "{line}")?;
        }
        output.flush()?;
    }
    Ok(target)
}

fn main() -> io::Result<()> {
    let bytes = report(&["tema=escuro", "fonte=14"])?;
    print!("{}", String::from_utf8_lossy(&bytes));
    Ok(())
}
