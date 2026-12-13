mod clima {
    const ZERO_ABSOLUTO: f64 = -273.15;

    pub struct Temperatura {
        celsius: f64,
    }

    impl Temperatura {
        pub fn de_celsius(graus: f64) -> Option<Temperatura> {
            if graus < ZERO_ABSOLUTO {
                None
            } else {
                Some(Temperatura { celsius: graus })
            }
        }

        pub fn de_fahrenheit(graus: f64) -> Option<Temperatura> {
            Temperatura::de_celsius((graus - 32.0) * 5.0 / 9.0)
        }

        pub fn celsius(&self) -> f64 {
            self.celsius
        }

        pub fn fahrenheit(&self) -> f64 {
            self.celsius * 9.0 / 5.0 + 32.0
        }
    }
}

fn main() {
    match clima::Temperatura::de_celsius(25.0) {
        Some(t) => println!("{:.1} °C = {:.1} °F", t.celsius(), t.fahrenheit()),
        None => println!("temperatura impossível"),
    }
}
