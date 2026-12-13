package main

import "math"

// Forma é qualquer coisa que sabe a própria área.
type Forma interface {
	Area() float64
}

type Retangulo struct {
	Largura, Altura float64
}

func (r Retangulo) Area() float64 {
	return r.Largura * r.Altura
}

type Circulo struct {
	Raio float64
}

func (c Circulo) Area() float64 {
	return math.Pi * c.Raio * c.Raio
}

// Area devolve a área de uma forma.
func Area(f Forma) float64 {
	return f.Area()
}
