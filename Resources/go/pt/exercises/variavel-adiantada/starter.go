package main

import "fmt"

var total = anota("total", preco*quantidade)

var preco = anota("preco", 5)

var quantidade = anota("quantidade", 3)

func init() {
	fmt.Print("init ", total, "; ")
}

func anota(nome string, valor int) int {
	fmt.Print(nome, " ", valor, "; ")
	return valor
}

func main() {
	fmt.Println("main", total)
}
