// Dá a volta também no volume: 250 + 10 vira 4.
fn aumentar(volume: u8, passo: u8) -> u8 { volume.wrapping_add(passo) }
fn diminuir(volume: u8, passo: u8) -> u8 { volume.wrapping_sub(passo) }
fn proxima_cor(cor: u8) -> u8 { cor.wrapping_add(1) }
