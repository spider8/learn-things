package main

import "slices"

// RemoveAt returns the names without the one at position i. The slice it receives doesn't change.
func RemoveAt(names []string, i int) []string {
	return slices.Delete(slices.Clone(names), i, i+1)
}
