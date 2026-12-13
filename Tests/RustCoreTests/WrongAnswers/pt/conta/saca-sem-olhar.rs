struct Conta {
    titular: String,
    saldo: i64,
}

impl Conta {
    fn new(titular: &str) -> Self {
        Conta { titular: titular.to_string(), saldo: 0 }
    }

    fn depositar(&mut self, centavos: i64) {
        self.saldo += centavos;
    }

    // Desconta antes de conferir.
    fn sacar(&mut self, centavos: i64) -> bool {
        self.saldo -= centavos;
        self.saldo >= 0
    }

    fn extrato(&self) -> String {
        format!("{}: R$ {}.{:02}", self.titular, self.saldo / 100, self.saldo % 100)
    }
}

fn main() {}
