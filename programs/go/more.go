package main

import (
	"fmt"
	"time"
)

func boil(what string, wait time.Duration, ready chan<- string) {
	time.Sleep(wait)
	ready <- what
}

func main() {
	ready := make(chan string)

	go boil("Tea", 900*time.Millisecond, ready)
	go boil("Egg", 300*time.Millisecond, ready)

	for range 2 {
		fmt.Println(<-ready, "is ready")
	}
}
