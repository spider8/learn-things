package main

import "fmt"

type Cents int

// Uses %d for the cents: 705 becomes $7.5.
func (c Cents) String() string {
	return fmt.Sprintf("$%d.%d", int(c)/100, int(c)%100)
}
