package main

// Troca os endereços, que são cópias locais: nada muda fora.
func Trocar(a, b *int) {
	a, b = b, a
	_, _ = a, b
}
