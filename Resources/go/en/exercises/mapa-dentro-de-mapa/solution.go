package main

// Record adds quantity to the store's sales of product.
func Record(sales map[string]map[string]int, store, product string, quantity int) {
	if sales[store] == nil {
		sales[store] = map[string]int{}
	}
	sales[store][product] += quantity
}
