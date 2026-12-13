package main

import "strings"

// Usa o primeiro byte: quebra a letra acentuada ao meio.
func PorInicial(nomes []string) map[string][]string {
	grupos := map[string][]string{}
	for _, nome := range nomes {
		if nome == "" {
			continue
		}
		chave := strings.ToUpper(nome[:1])
		grupos[chave] = append(grupos[chave], nome)
	}
	return grupos
}
