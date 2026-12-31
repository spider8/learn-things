mod weather {
    const ABSOLUTE_ZERO: f64 = -273.15;

    pub struct Temperature {
        celsius: f64,
    }

    impl Temperature {
        pub fn from_celsius(degrees: f64) -> Option<Temperature> {
            // Toda comparação com NaN é falsa: ele cai no None junto com o que é frio demais.
            if degrees >= ABSOLUTE_ZERO {
                Some(Temperature { celsius: degrees })
            } else {
                None
            }
        }

        pub fn from_fahrenheit(degrees: f64) -> Option<Temperature> {
            Temperature::from_celsius((degrees - 32.0) * 5.0 / 9.0)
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
    match weather::Temperature::from_celsius(25.0) {
        Some(t) => println!("{:.1} °C = {:.1} °F", t.celsius(), t.fahrenheit()),
        None => println!("temperatura impossível"),
    }
}
