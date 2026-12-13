package main

import "cmp"

// Max returns the largest element of a non-empty list.
func Max[T cmp.Ordered](list []T) T {
	largest := list[0]
	for _, v := range list[1:] {
		if v > largest {
			largest = v
		}
	}
	return largest
}
