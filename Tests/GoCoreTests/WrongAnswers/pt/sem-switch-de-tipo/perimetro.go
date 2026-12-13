package main

import "math"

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

// Troca a fórmula: 2πr é o comprimento da circunferência, e não a área.
func (c Circulo) Area() float64 {
	return 2 * math.Pi * c.Raio
}

func Area(f Forma) float64 {
	return f.Area()
}
