package main

// Sem a atribuição dupla, o primeiro valor se perde.
func Trocar(a, b *int) {
	*a = *b
	*b = *a
}
