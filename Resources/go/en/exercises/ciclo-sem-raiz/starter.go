package main

import (
	"fmt"
	"runtime"
	"weak"
)

type Node struct{ other *Node }

// circle links two objects to each other.
func circle() (*Node, weak.Pointer[Node]) {
	a, b := &Node{}, &Node{}
	a.other, b.other = b, a
	return a, weak.Make(b)
}

func main() {
	a, watcher := circle()
	runtime.GC()
	fmt.Println(watcher.Value() != nil)
	runtime.KeepAlive(a)

	a = nil
	runtime.GC()
	fmt.Println(watcher.Value() != nil)
}
