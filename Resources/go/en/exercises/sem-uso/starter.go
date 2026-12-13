// Make it compile: this function calculates something nobody uses.

package main

// Area returns the area of a rectangle.
func Area(width int, height int) int {
	perimeter := 2 * (width + height)
	return width * height
}
