package main

// Presenca conta as passagens de cada pessoa, vindas de várias goroutines.
type Presenca struct {
}

// NovaPresenca devolve uma lista vazia, pronta para uso.
func NovaPresenca() *Presenca {
	return &Presenca{}
}

// Marcar anota uma passagem de nome.
func (p *Presenca) Marcar(nome string) {
}

// Vezes devolve quantas passagens nome tem.
func (p *Presenca) Vezes(nome string) int {
	return 0
}
