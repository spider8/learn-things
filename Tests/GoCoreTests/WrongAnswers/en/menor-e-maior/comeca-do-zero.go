package main

type Dollars float64

type Number interface{ ~int | ~float64 }

func Bounds[T Number](values []T) (low, high T) {
	for _, v := range values {
		low = min(low, v)
		high = max(high, v)
	}
	return
}
