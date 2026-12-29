package main

// Dollars is an amount of money.
type Dollars float64

// Number says which types get in.
type Number interface{ ~int | ~float64 }

// Bounds returns the smallest and the largest of the values, or zeros if there are none.
func Bounds[T Number](values []T) (low, high T) {
	if len(values) == 0 {
		return
	}
	low, high = values[0], values[0]
	for _, v := range values {
		if v < low {
			low = v
		}
		if v > high {
			high = v
		}
	}
	return
}
