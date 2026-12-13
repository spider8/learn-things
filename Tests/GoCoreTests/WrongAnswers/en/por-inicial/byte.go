package main

import "strings"

// Uses the first byte: splits the accented letter in half.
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
