package main

import "fmt"

// Treats a grade of zero as missing.
func Status(grades map[string]int, name string) string {
	if grades[name] == 0 {
		return "no grade"
	}
	return fmt.Sprintf("grade %d", grades[name])
}
