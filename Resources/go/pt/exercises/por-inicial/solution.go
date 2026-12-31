package main

import "strings"

// ByInitial agrupa os nomes pela inicial em maiúscula, na ordem em que aparecem.
func ByInitial(names []string) map[string][]string {
	groups := map[string][]string{}
	for _, name := range names {
		if name == "" {
			continue
		}
		key := strings.ToUpper(string([]rune(name)[0]))
		groups[key] = append(groups[key], name)
	}
	return groups
}
