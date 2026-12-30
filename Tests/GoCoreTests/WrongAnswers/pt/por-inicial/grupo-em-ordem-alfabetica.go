package main

import (
	"slices"
	"strings"
)

// PorInicial agrupa os nomes pela inicial em maiúscula, na ordem em que aparecem.
func PorInicial(nomes []string) map[string][]string {
	grupos := map[string][]string{}
	for _, nome := range nomes {
		if nome == "" {
			continue
		}
		chave := strings.ToUpper(string([]rune(nome)[0]))
		grupos[chave] = append(grupos[chave], nome)
	}
	for _, grupo := range grupos {
		slices.Sort(grupo)
	}
	return grupos
}
