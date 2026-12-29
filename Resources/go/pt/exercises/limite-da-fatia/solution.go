package main

// Podio devolve os três primeiros da classificação, ou todos, se houver menos.
func Podio(nomes []string) []string {
	n := min(3, len(nomes))
	return nomes[:n:n]
}
