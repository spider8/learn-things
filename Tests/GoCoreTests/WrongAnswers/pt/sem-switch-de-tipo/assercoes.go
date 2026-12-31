package main

import "math"

type Shape interface {
	Area() float64
}

type Rectangle struct {
	Width, Height float64
}

func (r Rectangle) Area() float64 { return r.Width * r.Height }

type Circle struct {
	Radius float64
}

func (c Circle) Area() float64 { return math.Pi * c.Radius * c.Radius }

// Pergunta o tipo com asserções: cada forma nova ainda obriga a mexer em Area.
func Area(f Shape) float64 {
	if r, ok := f.(Rectangle); ok {
		return r.Width * r.Height
	}
	if c, ok := f.(Circle); ok {
		return math.Pi * c.Radius * c.Radius
	}
	return 0
}
