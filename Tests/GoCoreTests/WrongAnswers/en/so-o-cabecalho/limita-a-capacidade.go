package main

func Header(file []byte, n int) []byte {
	n = min(n, len(file))
	return file[:n:n]
}
