package main

// Dollars is an amount of money.
type Dollars float64

// Number says which types get in.
type Number interface{ any }

// Bounds returns the smallest and the largest of the values, or zeros if there are none.
func Bounds[T Number](values []T) (low, high T) {
	return
}
