use playground::Temperatura;

fn main() {
    let t = Temperatura::celsius(25.0);
    println!("{:.1} °C = {:.1} °F", t.em_celsius(), t.em_fahrenheit());
}
