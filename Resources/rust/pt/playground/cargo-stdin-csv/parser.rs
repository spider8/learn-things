pub fn ler_linha(linha: &str) -> Result<(&str, i32), &'static str> {
    let (nome, bruto) = linha.split_once(',').ok_or("sem vírgula")?;
    let nome = nome.trim();
    if nome.is_empty() {
        return Err("nome vazio");
    }
    let valor = bruto.trim().parse::<i32>().map_err(|_| "número inválido")?;
    Ok((nome, valor))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn interpreta_espacos() {
        assert_eq!(ler_linha(" Sol , 15 "), Ok(("Sol", 15)));
        assert_eq!(ler_linha("sem_virgula"), Err("sem vírgula"));
    }
}
