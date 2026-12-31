package main

func Record(sales map[string]map[string]int, store, product string, quantity int) {
	if sales[store] == nil {
		return
	}
	sales[store][product] += quantity
}
