package main

import "slices"

func Header(file []byte, n int) []byte {
	return slices.Clone(file[:n])
}
