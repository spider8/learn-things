use std::collections::HashMap;

#[derive(Debug, PartialEq, Eq)]
enum ErroBanco {
    ValorInvalido,
    ContaInexistente,
    SaldoInsuficiente,
    MesmaConta,
    Estouro,
}

struct Banco {
    contas: HashMap<String, i64>,
    registros: Vec<String>,
}

impl Banco {
    fn new() -> Self {
        Self { contas: HashMap::new(), registros: Vec::new() }
    }

    fn abrir(&mut self, _conta: &str) -> bool { false }
    fn saldo(&self, _conta: &str) -> Option<i64> { None }
    fn depositar(&mut self, _conta: &str, _centavos: i64) -> Result<i64, ErroBanco> {
        Err(ErroBanco::ContaInexistente)
    }
    fn sacar(&mut self, _conta: &str, _centavos: i64) -> Result<i64, ErroBanco> {
        Err(ErroBanco::ContaInexistente)
    }
    fn transferir(&mut self, _de: &str, _para: &str, _centavos: i64) -> Result<(), ErroBanco> {
        Err(ErroBanco::ContaInexistente)
    }
    fn historico(&self) -> &[String] { &self.registros }
}

fn main() {
    let mut b = Banco::new();
    b.abrir("Ana");
    println!("{:?}", b.saldo("Ana"));
}
