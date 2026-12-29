package main

func Registrar(vendas map[string]map[string]int, loja, produto string, quantidade int) {
	total := vendas[loja][produto] + quantidade
	vendas[loja] = map[string]int{}
	vendas[loja][produto] = total
}
