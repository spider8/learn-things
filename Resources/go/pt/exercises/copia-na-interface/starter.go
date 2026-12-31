package main

import "fmt"

type Shape interface {
	Area() float64
}

type Rectangle struct {
	Width, Height float64
}

func (r Rectangle) Area() float64 {
	return r.Width * r.Height
}

func main() {
	r := Rectangle{Width: 3, Height: 2}
	var s Shape = r
	r.Width = 10
	fmt.Println(s.Area(), r.Area())
}
