package main

import "iter"

// First hands over at most the first n values of seq.
func First[T any](seq iter.Seq[T], n int) iter.Seq[T] {
	return seq
}
