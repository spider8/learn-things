package main

func Remover(nomes []string, i int) []string {
	return append(nomes[:i], nomes[i+1:]...)
}
