package main

import "slices"

// Header returns the first n bytes, without holding the rest of the file in memory.
func Header(file []byte, n int) []byte {
	return slices.Clone(file[:min(n, len(file))])
}
