package main

import "fmt"

// Band returns "high" or "normal", followed by double the value.
func Band(value int) string {
	double := value * 2
	if double >= 100 {
		return fmt.Sprintf("high %d", double)
	}
	return fmt.Sprintf("normal %d", double)
}
