package main

// Shape is anything that knows its own area, in square meters.
type Shape interface {
	Area() float64
}

type Square struct {
	Side float64
}

func (s Square) Area() float64 {
	return float64(int(s.Side * s.Side))
}

// TotalArea adds up the areas of two shapes.
func TotalArea(a, b Shape) float64 {
	return a.Area() + b.Area()
}

// Floor returns the area of two square rooms, given their sides.
func Floor(living, bedroom float64) float64 {
	return TotalArea(Square{Side: living}, Square{Side: bedroom})
}
