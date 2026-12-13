package main

import "fmt"

// Status returns "grade N" for someone in the map, and "no grade" for someone who isn't.
func Status(grades map[string]int, name string) string {
	grade, ok := grades[name]
	if !ok {
		return "no grade"
	}
	return fmt.Sprintf("grade %d", grade)
}
