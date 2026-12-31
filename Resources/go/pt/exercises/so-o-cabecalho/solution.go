package main

import "slices"

// Header devolve os primeiros n bytes, sem segurar o resto do arquivo na memória.
func Header(file []byte, n int) []byte {
	return slices.Clone(file[:min(n, len(file))])
}
