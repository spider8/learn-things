package main

import "iter"

// Countdown counts from n down to 1.
func Countdown(n int) iter.Seq[int] {
	return func() {
		for i := n; i >= 1; i-- {
			yield(i)
		}
	}
}
