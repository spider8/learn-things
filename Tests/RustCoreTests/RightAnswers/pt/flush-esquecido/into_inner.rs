use std::io::{self, BufWriter, Write};

fn relatorio(linhas: &[&str]) -> io::Result<Vec<u8>> {
    let mut saida = BufWriter::new(Vec::new());
    for linha in linhas {
        writeln!(saida, "{linha}")?;
    }
    Ok(saida.into_inner()?)
}

fn main() -> io::Result<()> {
    let bytes = relatorio(&["tema=escuro", "fonte=14"])?;
    print!("{}", String::from_utf8_lossy(&bytes));
    Ok(())
}
