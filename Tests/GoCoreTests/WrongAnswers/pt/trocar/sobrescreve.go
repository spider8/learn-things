package main

// Sem a atribuição dupla, o primeiro valor se perde.
func Swap(a, b *int) {
	*a = *b
	*b = *a
}
