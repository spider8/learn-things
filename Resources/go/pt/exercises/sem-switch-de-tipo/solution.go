package main

import "math"

// Shape é qualquer coisa que sabe a própria área.
type Shape interface {
	Area() float64
}

type Rectangle struct {
	Width, Height float64
}

func (r Rectangle) Area() float64 {
	return r.Width * r.Height
}

type Circle struct {
	Radius float64
}

func (c Circle) Area() float64 {
	return math.Pi * c.Radius * c.Radius
}

// Area devolve a área de uma forma.
func Area(s Shape) float64 {
	return s.Area()
}
