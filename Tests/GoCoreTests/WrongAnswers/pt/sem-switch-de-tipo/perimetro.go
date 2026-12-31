package main

import "math"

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

// Troca a fórmula: 2πr é o comprimento da circunferência, e não a área.
func (c Circle) Area() float64 {
	return 2 * math.Pi * c.Radius
}

func Area(s Shape) float64 {
	return s.Area()
}
