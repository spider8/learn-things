package main

// Swap troca os valores das variáveis apontadas por a e b.
func Swap(a, b *int) {
	*a, *b = *b, *a
}
