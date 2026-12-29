use std::io::{self, BufWriter, Write};

fn relatorio(linhas: &[&str]) -> io::Result<Vec<u8>> {
    let destino: Vec<u8> = Vec::new();
    let mut saida = BufWriter::new(destino.clone());
    for linha in linhas {
        writeln!(saida, "{linha}")?;
    }
    saida.flush()?;
    Ok(destino)
}

fn main() -> io::Result<()> {
    let bytes = relatorio(&["tema=escuro", "fonte=14"])?;
    print!("{}", String::from_utf8_lossy(&bytes));
    Ok(())
}
