package main

import "fmt"

type Forma interface {
	Area() float64
}

type Retangulo struct {
	Largura, Altura float64
}

func (r Retangulo) Area() float64 {
	return r.Largura * r.Altura
}

func main() {
	r := Retangulo{Largura: 3, Altura: 2}
	var f Forma = r
	r.Largura = 10
	fmt.Println(f.Area(), r.Area())
}
