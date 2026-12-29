package main

func Registrar(vendas map[string]map[string]int, loja, produto string, quantidade int) {
	if vendas[loja] == nil {
		return
	}
	vendas[loja][produto] += quantidade
}
