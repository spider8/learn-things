package main

import "iter"

// Regressiva conta de n até 1.
func Regressiva(n int) iter.Seq[int] {
	return func() {
		for i := n; i >= 1; i-- {
			yield(i)
		}
	}
}
