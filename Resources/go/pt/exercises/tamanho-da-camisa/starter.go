package main

// Size é o tamanho de uma camisa. O valor zero é Undefined.
type Size int

const (
	Undefined Size = iota
	S
	M
	L
	XL
)

// ParseSize converte o texto de um formulário num Size.
func ParseSize(text string) (Size, error) {
	return Undefined, nil
}
