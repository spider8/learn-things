package main

import "slices"

func Cabecalho(arquivo []byte, n int) []byte {
	return slices.Clone(arquivo[:n])
}
