package main

import "math"

type Forma interface {
	Area() float64
}

type Retangulo struct {
	Largura, Altura float64
}

func (r Retangulo) Area() float64 { return r.Largura * r.Altura }

type Circulo struct {
	Raio float64
}

func (c Circulo) Area() float64 { return math.Pi * c.Raio * c.Raio }

// Pergunta o tipo com asserções: cada forma nova ainda obriga a mexer em Area.
func Area(f Forma) float64 {
	if r, ok := f.(Retangulo); ok {
		return r.Largura * r.Altura
	}
	if c, ok := f.(Circulo); ok {
		return math.Pi * c.Raio * c.Raio
	}
	return 0
}
