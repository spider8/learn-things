package main

func Repetidos(itens []string) []string {
	vezes := map[string]int{}
	for _, item := range itens {
		vezes[item]++
	}
	var repetidos []string
	for item, n := range vezes {
		if n > 1 {
			repetidos = append(repetidos, item)
		}
	}
	return repetidos
}
