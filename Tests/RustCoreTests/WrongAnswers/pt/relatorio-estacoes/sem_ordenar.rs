// Soma certo, mas um HashMap entrega as estações em qualquer ordem.
use std::collections::HashMap;

fn relatorio(texto: &str) -> Result<Vec<(String, i64)>, usize> {
    let mut totais: HashMap<&str, i64> = HashMap::new();
    for (i, linha) in texto.lines().enumerate() {
        let numero = i + 1;
        let linha = linha.trim();
        if linha.is_empty() {
            continue;
        }
        let (nome, resto) = linha.split_once(',').ok_or(numero)?;
        let nome = nome.trim();
        if nome.is_empty() {
            return Err(numero);
        }
        let valor: i32 = resto.trim().parse().map_err(|_| numero)?;
        *totais.entry(nome).or_insert(0) += i64::from(valor);
    }
    Ok(totais.into_iter().map(|(k, v)| (k.to_string(), v)).collect())
}

fn main() {
    println!("{:?}", relatorio("Sol,12\n\nLua,-3\nSol,8"));
}
