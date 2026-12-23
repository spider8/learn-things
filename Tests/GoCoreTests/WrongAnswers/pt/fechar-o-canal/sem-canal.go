package main

func Quadrados(n int) []int {
	var lista []int
	for i := 1; i <= n; i++ {
		lista = append(lista, i*i)
	}
	return lista
}
