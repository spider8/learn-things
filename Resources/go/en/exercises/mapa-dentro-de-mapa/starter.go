package main

// Record adds quantity to the store's sales of product.
func Record(sales map[string]map[string]int, store, product string, quantity int) {
	sales[store][product] += quantity
}
