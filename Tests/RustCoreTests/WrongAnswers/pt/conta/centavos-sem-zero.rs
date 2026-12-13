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

    fn sacar(&mut self, centavos: i64) -> bool {
        if centavos >= self.saldo {
            return false;
        }
        self.saldo -= centavos;
        true
    }

    fn extrato(&self) -> String {
        format!("{}: R$ {}.{}", self.titular, self.saldo / 100, self.saldo % 100)
    }
}

fn main() {}
