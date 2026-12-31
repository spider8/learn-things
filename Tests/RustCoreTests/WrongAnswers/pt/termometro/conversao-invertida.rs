mod weather {
    pub struct Temperature {
        celsius: f64,
    }

    impl Temperature {
        pub fn from_celsius(degrees: f64) -> Option<Temperature> {
            if degrees < -273.15 { None } else { Some(Temperature { celsius: degrees }) }
        }

        // Usa a fórmula de Celsius para Fahrenheit no sentido errado.
        pub fn from_fahrenheit(degrees: f64) -> Option<Temperature> {
            Temperature::from_celsius(degrees * 9.0 / 5.0 + 32.0)
        }

        pub fn celsius(&self) -> f64 {
            self.celsius
        }

        pub fn fahrenheit(&self) -> f64 {
            self.celsius * 9.0 / 5.0 + 32.0
        }
    }
}

fn main() {}
