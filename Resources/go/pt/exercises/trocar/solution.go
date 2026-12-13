package main

// Trocar troca os valores das variáveis apontadas por a e b.
func Trocar(a, b *int) {
	*a, *b = *b, *a
}
