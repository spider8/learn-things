package main

import "math"

type Rectangle struct {
	Width, Height float64
}

type Circle struct {
	Radius float64
}

// Area returns the area of a shape.
func Area(s any) float64 {
	switch s := s.(type) {
	case Rectangle:
		return s.Width * s.Height
	case Circle:
		return math.Pi * s.Radius * s.Radius
	}
	return 0
}
