package main

import "iter"

// Regressiva conta de n até 1.
func Regressiva(n int) iter.Seq[int] {
	return func(yield func(int) bool) {
		for i := n; i >= 1; i-- {
			if !yield(i) {
				return
			}
		}
	}
}
