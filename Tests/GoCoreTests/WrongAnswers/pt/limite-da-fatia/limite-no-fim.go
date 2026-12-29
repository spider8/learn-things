package main

func Podio(nomes []string) []string {
	n := min(3, len(nomes))
	return nomes[:n:len(nomes)]
}
