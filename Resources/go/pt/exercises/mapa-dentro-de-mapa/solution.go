package main

// Record soma quantidade às vendas de produto na loja.
func Record(sales map[string]map[string]int, store, product string, quantity int) {
	if sales[store] == nil {
		sales[store] = map[string]int{}
	}
	sales[store][product] += quantity
}
