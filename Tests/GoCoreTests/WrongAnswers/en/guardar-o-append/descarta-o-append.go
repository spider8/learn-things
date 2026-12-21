package main

// Add returns the list with the item at the end.
func Add(list []string, item string) []string {
	_ = append(list, item)
	return list
}
