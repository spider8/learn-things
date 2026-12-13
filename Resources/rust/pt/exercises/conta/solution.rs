struct Conta {
    titular: String,
    saldo: i64,
}

impl Conta {
    fn new(titular: &str) -> Self {
        Conta { titular: titular.to_string(), saldo: 0 }
    }

    fn depositar(&mut self, centavos: i64) {
        if centavos > 0 {
            self.saldo += centavos;
        }
    }

    fn sacar(&mut self, centavos: i64) -> bool {
        if centavos <= 0 || centavos > self.saldo {
            return false;
        }
        self.saldo -= centavos;
        true
    }

    fn extrato(&self) -> String {
        format!("{}: R$ {}.{:02}", self.titular, self.saldo / 100, self.saldo % 100)
    }
}

fn main() {
    let mut conta = Conta::new("Ana");
    conta.depositar(10_000);
    let deu = conta.sacar(2_550);
    println!("{} (saque: {deu})", conta.extrato());
}
