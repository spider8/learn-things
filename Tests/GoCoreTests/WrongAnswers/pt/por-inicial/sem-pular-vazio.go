package main

import "strings"

func ByInitial(names []string) map[string][]string {
	groups := map[string][]string{}
	for _, name := range names {
		key := ""
		for _, r := range name {
			key = strings.ToUpper(string(r))
			break
		}
		groups[key] = append(groups[key], name)
	}
	return groups
}
