package main

import "fmt"

// Cents is an amount of money, counted in cents.
type Cents int

// String shows the amount as $12.34.
func (c Cents) String() string {
	return fmt.Sprintf("$%d.%02d", c/100, c%100)
}
