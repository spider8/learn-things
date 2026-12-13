package main

import "math"

type Retangulo struct {
	Largura, Altura float64
}

type Circulo struct {
	Raio float64
}

// Area devolve a área de uma forma.
func Area(f any) float64 {
	switch f := f.(type) {
	case Retangulo:
		return f.Largura * f.Altura
	case Circulo:
		return math.Pi * f.Raio * f.Raio
	}
	return 0
}
