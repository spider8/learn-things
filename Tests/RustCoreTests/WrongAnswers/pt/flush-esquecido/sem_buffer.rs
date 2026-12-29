use std::io::{self, Write};

fn relatorio(linhas: &[&str]) -> io::Result<Vec<u8>> {
    let mut destino = Vec::new();
    for linha in linhas {
        writeln!(destino, "{linha}")?;
    }
    destino.flush()?;
    Ok(destino)
}

fn main() -> io::Result<()> {
    let bytes = relatorio(&["tema=escuro", "fonte=14"])?;
    print!("{}", String::from_utf8_lossy(&bytes));
    Ok(())
}
