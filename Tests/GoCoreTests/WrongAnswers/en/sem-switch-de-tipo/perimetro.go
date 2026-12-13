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

// Mixes up the formula: 2πr is the circumference, not the area.
func (c Circle) Area() float64 {
	return 2 * math.Pi * c.Radius
}

func Area(s Shape) float64 {
	return s.Area()
}
