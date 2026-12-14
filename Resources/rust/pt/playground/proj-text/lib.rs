use std::collections::HashMap;

#[derive(Debug, PartialEq, Eq)]
pub struct RelatorioTexto {
    pub linhas: usize,
    pub palavras: usize,
    pub caracteres: usize,
    pub principais: Vec<(String, usize)>,
}

pub fn analisar(texto: &str, top: usize) -> RelatorioTexto {
    let mut freq: HashMap<String, usize> = HashMap::new();
    let mut total = 0usize;
    for bruta in texto.split_whitespace() {
        let limpa = bruta.trim_matches(|c: char| !c.is_alphanumeric()).to_lowercase();
        if !limpa.is_empty() {
            total += 1;
            *freq.entry(limpa).or_insert(0) += 1;
        }
    }
    let mut ranking: Vec<_> = freq.into_iter().collect();
    ranking.sort_by(|a, b| b.1.cmp(&a.1).then_with(|| a.0.cmp(&b.0)));
    ranking.truncate(top);
    RelatorioTexto {
        linhas: texto.lines().count(),
        palavras: total,
        caracteres: texto.chars().count(),
        principais: ranking,
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn normaliza_acentos() {
        let r = analisar("Água, água! Café.", 2);
        assert_eq!(r.palavras, 3);
        assert_eq!(r.principais, vec![("água".into(), 2), ("café".into(), 1)]);
    }
}
