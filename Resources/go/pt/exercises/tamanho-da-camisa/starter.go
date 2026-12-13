package main

// Tamanho é o tamanho de uma camisa. O valor zero é Indefinido.
type Tamanho int

const (
	Indefinido Tamanho = iota
	P
	M
	G
	GG
)

// LerTamanho converte o texto de um formulário num Tamanho.
func LerTamanho(texto string) (Tamanho, error) {
	return Indefinido, nil
}
