package main

// Cabecalho devolve os primeiros n bytes, sem segurar o resto do arquivo na memória.
func Cabecalho(arquivo []byte, n int) []byte {
	return arquivo[:n]
}
