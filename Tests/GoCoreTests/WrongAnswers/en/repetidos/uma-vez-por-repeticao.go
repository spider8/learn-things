package main

import "slices"

func Repeated(items []string) []string {
	seen := map[string]bool{}
	var repeated []string
	for _, item := range items {
		if seen[item] {
			repeated = append(repeated, item)
		}
		seen[item] = true
	}
	slices.Sort(repeated)
	return repeated
}
