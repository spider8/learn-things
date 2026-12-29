package main

// Registrar soma quantidade às vendas de produto na loja.
func Registrar(vendas map[string]map[string]int, loja, produto string, quantidade int) {
	if vendas[loja] == nil {
		vendas[loja] = map[string]int{}
	}
	vendas[loja][produto] += quantidade
}
