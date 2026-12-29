package main

func Podio(nomes []string) []string {
	if len(nomes) < 3 {
		return nomes
	}
	return nomes[:3:3]
}
