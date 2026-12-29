package main

func Cabecalho(arquivo []byte, n int) []byte {
	n = min(n, len(arquivo))
	return arquivo[:n:n]
}
