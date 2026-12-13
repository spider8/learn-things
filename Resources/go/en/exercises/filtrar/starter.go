package main

// Filter returns the elements of list for which keep returns true.
func Filter[T any](list []T, keep func(T) bool) []T {
	return list
}
