package main

import "fmt"

type Placar struct {
	Casa, Visitante int
}

func main() {
	primeiro := Placar{Casa: 1, Visitante: 0}
	final := primeiro
	final.Visitante = 2
	fmt.Println(primeiro, final, primeiro == final)
}
