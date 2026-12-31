package main

func Record(sales map[string]map[string]int, store, product string, quantity int) {
	total := sales[store][product] + quantity
	sales[store] = map[string]int{}
	sales[store][product] = total
}
