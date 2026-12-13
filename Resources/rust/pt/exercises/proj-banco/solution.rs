use std::collections::HashMap;

#[derive(Debug, PartialEq, Eq)]
enum ErroBanco {
    ValorInvalido,
    ContaInexistente,
    SaldoInsuficiente,
    MesmaConta,
}

struct Banco {
    contas: HashMap<String, i64>,
    registros: Vec<String>,
}

impl Banco {
    fn new() -> Self {
        Self { contas: HashMap::new(), registros: Vec::new() }
    }

    fn abrir(&mut self, conta: &str) -> bool {
        let nome = conta.trim();
        if nome.is_empty() || self.contas.contains_key(nome) {
            return false;
        }
        self.contas.insert(nome.to_string(), 0);
        true
    }

    fn saldo(&self, conta: &str) -> Option<i64> {
        self.contas.get(conta).copied()
    }

    fn depositar(&mut self, conta: &str, centavos: i64) -> Result<i64, ErroBanco> {
        if centavos <= 0 { return Err(ErroBanco::ValorInvalido); }
        let s = self.contas.get_mut(conta).ok_or(ErroBanco::ContaInexistente)?;
        *s += centavos;
        let novo = *s;
        self.registros.push(format!("+{centavos} {conta}"));
        Ok(novo)
    }

    fn sacar(&mut self, conta: &str, centavos: i64) -> Result<i64, ErroBanco> {
        if centavos <= 0 { return Err(ErroBanco::ValorInvalido); }
        let s = self.contas.get_mut(conta).ok_or(ErroBanco::ContaInexistente)?;
        if *s < centavos { return Err(ErroBanco::SaldoInsuficiente); }
        *s -= centavos;
        let novo = *s;
        self.registros.push(format!("-{centavos} {conta}"));
        Ok(novo)
    }

    fn transferir(&mut self, de: &str, para: &str, centavos: i64) -> Result<(), ErroBanco> {
        if centavos <= 0 { return Err(ErroBanco::ValorInvalido); }
        if de == para { return Err(ErroBanco::MesmaConta); }
        let saldo_origem = self.contas.get(de).copied().ok_or(ErroBanco::ContaInexistente)?;
        if !self.contas.contains_key(para) {
            return Err(ErroBanco::ContaInexistente);
        }
        if saldo_origem < centavos {
            return Err(ErroBanco::SaldoInsuficiente);
        }
        *self.contas.get_mut(de).unwrap() -= centavos;
        *self.contas.get_mut(para).unwrap() += centavos;
        self.registros.push(format!("{de}->{para} {centavos}"));
        Ok(())
    }

    fn historico(&self) -> &[String] { &self.registros }
}

fn main() {
    let mut b = Banco::new();
    b.abrir("Ana");
    let _ = b.depositar("Ana", 500);
    println!("{:?}", b.saldo("Ana"));
}
