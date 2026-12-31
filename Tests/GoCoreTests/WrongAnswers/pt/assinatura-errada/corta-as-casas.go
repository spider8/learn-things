package main

// Shape é qualquer coisa que sabe a própria área, em metros quadrados.
type Shape interface {
	Area() float64
}

type Square struct {
	Side float64
}

func (s Square) Area() float64 {
	return float64(int(s.Side * s.Side))
}

// TotalArea soma as áreas de duas formas.
func TotalArea(a, b Shape) float64 {
	return a.Area() + b.Area()
}

// Floor devolve a área de dois cômodos quadrados, dados os lados.
func Floor(living, bedroom float64) float64 {
	return TotalArea(Square{Side: living}, Square{Side: bedroom})
}
