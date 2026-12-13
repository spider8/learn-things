// Make it compile: the last line uses a variable that no longer exists.

package main

import "fmt"

// Band returns "high" or "normal", followed by double the value.
func Band(value int) string {
	if double := value * 2; double > 100 {
		return fmt.Sprintf("high %d", double)
	}
	return fmt.Sprintf("normal %d", double)
}
