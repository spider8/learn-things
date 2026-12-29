use std::io::{self, BufWriter, Write};

fn relatorio(linhas: &[&str]) -> io::Result<Vec<u8>> {
    let mut destino = Vec::new();
    {
        let mut saida = BufWriter::new(&mut destino);
        for linha in linhas {
            writeln!(saida, "{linha}")?;
        }
        saida.flush()?;
    }
    Ok(destino)
}

fn main() -> io::Result<()> {
    let bytes = relatorio(&["tema=escuro", "fonte=14"])?;
    print!("{}", String::from_utf8_lossy(&bytes));
    Ok(())
}
