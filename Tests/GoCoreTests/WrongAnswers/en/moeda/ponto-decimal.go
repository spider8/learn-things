package main

import "fmt"

type Cents int

// Divides as float64 and prints with %v: 2.50 comes out as 2.5, and 1500.00 as 1500.
func (c Cents) String() string {
	return fmt.Sprintf("$%v", float64(c)/100)
}
