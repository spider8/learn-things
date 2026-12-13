// Make it compile: the result of append isn't kept.

package main

// Add returns the list with the item at the end.
func Add(list []string, item string) []string {
	append(list, item)
	return list
}
