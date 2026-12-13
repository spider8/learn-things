package main

// Size is the size of a shirt. The zero value is Undefined.
type Size int

const (
	Undefined Size = iota
	S
	M
	L
	XL
)

// ParseSize converts the text from a form into a Size.
func ParseSize(text string) (Size, error) {
	return Undefined, nil
}
