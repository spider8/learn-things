package main

// Remover devolve os nomes sem o da posição i. A slice recebida não muda.
func Remover(nomes []string, i int) []string {
	var saida []string
	for _, nome := range nomes {
		if nome != nomes[i] {
			saida = append(saida, nome)
		}
	}
	return saida
}
