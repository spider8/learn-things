package main

import "iter"

func Regressiva(n int) iter.Seq[int] {
	return func(yield func(int) bool) {
		for ; n >= 1; n-- {
			if !yield(n) {
				return
			}
		}
	}
}
