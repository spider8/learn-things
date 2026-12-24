use std::collections::BTreeMap;

#[derive(Debug, PartialEq, Eq)]
pub enum ErroBanco { ValorInvalido, ContaInexistente, SaldoInsuficiente, MesmaConta, Estouro }

pub struct Banco {
    contas: BTreeMap<String, i64>,
    log: Vec<String>,
}

pub fn formatar_reais(centavos: i64) -> String {
    format!("R$ {},{:02}", centavos / 100, (centavos % 100).abs())
}

impl Default for Banco {
    fn default() -> Self { Self::new() }
}

impl Banco {
    pub fn new() -> Self { Self { contas: BTreeMap::new(), log: Vec::new() } }

    pub fn abrir(&mut self, nome: &str) -> bool {
        let n = nome.trim();
        if n.is_empty() || self.contas.contains_key(n) { return false; }
        self.contas.insert(n.to_string(), 0);
        true
    }

    pub fn depositar(&mut self, conta: &str, centavos: i64) -> Result<i64, ErroBanco> {
        if centavos <= 0 { return Err(ErroBanco::ValorInvalido); }
        let s = self.contas.get_mut(conta).ok_or(ErroBanco::ContaInexistente)?;
        let novo = s.checked_add(centavos).ok_or(ErroBanco::Estouro)?;
        *s = novo;
        self.log.push(format!("+{} em {conta}", formatar_reais(centavos)));
        Ok(novo)
    }

    pub fn transferir(&mut self, de: &str, para: &str, centavos: i64) -> Result<(), ErroBanco> {
        if centavos <= 0 { return Err(ErroBanco::ValorInvalido); }
        if de == para { return Err(ErroBanco::MesmaConta); }
        let origem = self.contas.get(de).copied().ok_or(ErroBanco::ContaInexistente)?;
        let destino = self.contas.get(para).copied().ok_or(ErroBanco::ContaInexistente)?;
        if origem < centavos { return Err(ErroBanco::SaldoInsuficiente); }
        let creditado = destino.checked_add(centavos).ok_or(ErroBanco::Estouro)?;
        self.contas.insert(de.to_string(), origem - centavos);
        self.contas.insert(para.to_string(), creditado);
        self.log.push(format!("{de} -> {para}: {}", formatar_reais(centavos)));
        Ok(())
    }

    pub fn saldos(&self) -> Vec<(&str, i64)> {
        self.contas.iter().map(|(k, &v)| (k.as_str(), v)).collect()
    }

    pub fn historico(&self) -> &[String] { &self.log }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn transferencia_atomica() {
        let mut b = Banco::new();
        b.abrir("Ana");
        b.abrir("Bia");
        b.depositar("Ana", 10_000).unwrap();
        assert_eq!(b.transferir("Ana", "Ghost", 500), Err(ErroBanco::ContaInexistente));
        assert_eq!(b.transferir("Ana", "Bia", 3_500), Ok(()));
        assert_eq!(b.saldos(), vec![("Ana", 6_500), ("Bia", 3_500)]);
    }

    #[test]
    fn estouro_nao_muda_saldos() {
        let mut b = Banco::new();
        b.abrir("Ana");
        b.abrir("Bia");
        b.depositar("Ana", 100).unwrap();
        b.depositar("Bia", i64::MAX).unwrap();
        assert_eq!(b.transferir("Ana", "Bia", 1), Err(ErroBanco::Estouro));
        assert_eq!(b.saldos(), vec![("Ana", 100), ("Bia", i64::MAX)]);
    }
}
