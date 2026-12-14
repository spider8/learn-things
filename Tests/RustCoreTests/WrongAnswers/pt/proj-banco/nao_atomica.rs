use std::collections::HashMap;
#[derive(Debug, PartialEq, Eq)]
enum ErroBanco { ValorInvalido, ContaInexistente, SaldoInsuficiente, MesmaConta, Estouro }
struct Banco { contas: HashMap<String, i64>, registros: Vec<String> }
impl Banco {
    fn new() -> Self { Self { contas: HashMap::new(), registros: Vec::new() } }
    fn abrir(&mut self, c: &str) -> bool { if c.trim().is_empty() || self.contas.contains_key(c) { return false; } self.contas.insert(c.into(), 0); true }
    fn saldo(&self, c: &str) -> Option<i64> { self.contas.get(c).copied() }
    fn depositar(&mut self, c: &str, v: i64) -> Result<i64, ErroBanco> { if v <= 0 { return Err(ErroBanco::ValorInvalido); } let s = self.contas.get_mut(c).ok_or(ErroBanco::ContaInexistente)?; *s += v; self.registros.push("d".into()); Ok(*s) }
    fn sacar(&mut self, c: &str, v: i64) -> Result<i64, ErroBanco> { if v <= 0 { return Err(ErroBanco::ValorInvalido); } let s = self.contas.get_mut(c).ok_or(ErroBanco::ContaInexistente)?; if *s < v { return Err(ErroBanco::SaldoInsuficiente); } *s -= v; self.registros.push("s".into()); Ok(*s) }
    fn transferir(&mut self, de: &str, para: &str, v: i64) -> Result<(), ErroBanco> {
        self.sacar(de, v)?;
        self.depositar(para, v)?;
        Ok(())
    }
    fn historico(&self) -> &[String] { &self.registros }
}
