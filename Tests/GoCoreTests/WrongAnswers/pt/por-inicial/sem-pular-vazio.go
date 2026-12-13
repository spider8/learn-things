package main

import "strings"

func PorInicial(nomes []string) map[string][]string {
	grupos := map[string][]string{}
	for _, nome := range nomes {
		chave := ""
		for _, r := range nome {
			chave = strings.ToUpper(string(r))
			break
		}
		grupos[chave] = append(grupos[chave], nome)
	}
	return grupos
}
