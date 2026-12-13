package main

// Põe cada runa no fim do resultado, e o texto sai na mesma ordem.
func Inverte(s string) string {
	resultado := ""
	for _, r := range s {
		resultado += string(r)
	}
	return resultado
}
