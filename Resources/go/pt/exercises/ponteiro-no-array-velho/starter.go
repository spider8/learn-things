package main

import "fmt"

type Ficha struct{ Nome string }

func main() {
	fichas := []Ficha{{"Ana"}}
	p := &fichas[0]
	fichas = append(fichas, Ficha{"Bia"})
	p.Nome = "Zé"
	fmt.Println(fichas[0].Nome, p.Nome)
}
