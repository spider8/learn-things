// Faça compilar: Quadrado tem um método Area, mas não o que Forma pede.

package main

// Forma é qualquer coisa que sabe a própria área, em metros quadrados.
type Forma interface {
	Area() float64
}

type Quadrado struct {
	Lado float64
}

func (q Quadrado) Area() int {
	return int(q.Lado * q.Lado)
}

// AreaTotal soma as áreas de duas formas.
func AreaTotal(a, b Forma) float64 {
	return a.Area() + b.Area()
}

// Piso devolve a área de dois cômodos quadrados, dados os lados.
func Piso(sala, quarto float64) float64 {
	return AreaTotal(Quadrado{Lado: sala}, Quadrado{Lado: quarto})
}
