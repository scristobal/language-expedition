package main

import (
	"errors"
	"fmt"
	"math"
	"os"
	"sort"
	"strings"
	"sync"
	"time"
)

func main() {
	var wait sync.WaitGroup
	wait.Add(1)
	go func() { defer wait.Done(); time.Sleep(time.Millisecond) }()
	wait.Wait()
	names := []string{"milk", "bread"}
	sort.Strings(names)
	fmt.Println(strings.Join(names, ", "), math.Sqrt(2), errors.New("no"))
	os.Exit(0)
}
