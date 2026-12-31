package main

import "strings"

// Usa o primeiro byte: quebra a letra acentuada ao meio.
func ByInitial(names []string) map[string][]string {
	groups := map[string][]string{}
	for _, name := range names {
		if name == "" {
			continue
		}
		key := strings.ToUpper(name[:1])
		groups[key] = append(groups[key], name)
	}
	return groups
}
