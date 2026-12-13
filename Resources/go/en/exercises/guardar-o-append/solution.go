package main

// Add returns the list with the item at the end.
func Add(list []string, item string) []string {
	list = append(list, item)
	return list
}
