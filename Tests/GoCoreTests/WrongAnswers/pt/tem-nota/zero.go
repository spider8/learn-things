package main

import "fmt"

// Trata a nota zero como ausente.
func Status(grades map[string]int, name string) string {
	if grades[name] == 0 {
		return "sem nota"
	}
	return fmt.Sprintf("nota %d", grades[name])
}
