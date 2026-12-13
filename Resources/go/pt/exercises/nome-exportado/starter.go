// Faça compilar: os nomes do pacote strings começam com maiúscula.

package main

import "strings"

// Limpar tira os espaços das pontas e devolve o texto em minúsculas.
func Limpar(texto string) string {
	return strings.toLower(strings.trimSpace(texto))
}
