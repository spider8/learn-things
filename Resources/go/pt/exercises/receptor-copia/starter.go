package main

import "fmt"

type Pessoa struct {
	Nome  string
	Idade int
}

func (p Pessoa) FazerAniversario() {
	p.Idade++
}

func main() {
	ana := Pessoa{Nome: "Ana", Idade: 30}
	ana.FazerAniversario()
	ana.FazerAniversario()
	fmt.Println(ana.Idade)
}
