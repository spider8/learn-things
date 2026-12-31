package main

// Troca os endereços, que são cópias locais: nada muda fora.
func Swap(a, b *int) {
	a, b = b, a
	_, _ = a, b
}
