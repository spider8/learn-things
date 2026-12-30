package main

import (
	"slices"
	"strings"
)

// ByInitial groups the names by their uppercase initial, in the order they appear.
func ByInitial(names []string) map[string][]string {
	groups := map[string][]string{}
	for _, name := range names {
		if name == "" {
			continue
		}
		key := strings.ToUpper(string([]rune(name)[0]))
		groups[key] = append(groups[key], name)
	}
	for _, group := range groups {
		slices.Sort(group)
	}
	return groups
}
