// Make it compile: the constraint needs to guarantee the > operator.

package main

// Max returns the largest element of a non-empty list.
func Max[T any](list []T) T {
	largest := list[0]
	for _, v := range list[1:] {
		if v > largest {
			largest = v
		}
	}
	return largest
}
