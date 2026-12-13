fn aumentar(volume: u8, passo: u8) -> u8 {
    volume.saturating_add(passo)
}

fn diminuir(volume: u8, passo: u8) -> u8 {
    volume.saturating_sub(passo)
}

fn proxima_cor(cor: u8) -> u8 {
    cor.wrapping_add(1)
}

fn main() {
    println!("{}", aumentar(250, 10));
}
