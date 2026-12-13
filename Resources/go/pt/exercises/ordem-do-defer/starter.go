package main

import "fmt"

func main() {
	refeicao := "café"
	defer fmt.Println("1:", refeicao)
	refeicao = "almoço"
	defer fmt.Println("2:", refeicao)
	refeicao = "jantar"
	fmt.Println("3:", refeicao)
}
