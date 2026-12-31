package main

// Põe cada runa no fim do resultado, e o texto sai na mesma ordem.
func Reverse(s string) string {
	result := ""
	for _, r := range s {
		result += string(r)
	}
	return result
}
