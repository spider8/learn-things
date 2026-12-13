package main

// Keeps the ones that should go.
func Filter[T any](list []T, keep func(T) bool) []T {
	var out []T
	for _, v := range list {
		if !keep(v) {
			out = append(out, v)
		}
	}
	return out
}
