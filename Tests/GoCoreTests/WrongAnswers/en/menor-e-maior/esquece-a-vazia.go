package main

type Dollars float64

type Number interface{ ~int | ~float64 }

func Bounds[T Number](values []T) (low, high T) {
	low, high = values[0], values[0]
	for _, v := range values {
		low = min(low, v)
		high = max(high, v)
	}
	return
}
