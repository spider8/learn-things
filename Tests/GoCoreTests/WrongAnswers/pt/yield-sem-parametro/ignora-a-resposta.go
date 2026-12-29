package main

import "iter"

func Regressiva(n int) iter.Seq[int] {
	return func(yield func(int) bool) {
		for i := n; i >= 1; i-- {
			yield(i)
		}
	}
}
