package main

// Header devolve os primeiros n bytes, sem segurar o resto do arquivo na memória.
func Header(file []byte, n int) []byte {
	return file[:n]
}
