// Command lockgen is the program the generated-files scenarios' templates
// name as the command that writes deps.lock (features/new.feature, above
// ID-NEW-68): a stand-in for a package manager's lockfile command that runs
// the same on every system. It writes deps.lock in the folder it runs in,
// the line "# written by lockgen" and then the name of each file in deps/,
// sorted, without its .txt. Given --fail it writes nothing, says "lockgen
// failed" on its standard error and exits 1.
package main

import (
	"fmt"
	"os"
	"path/filepath"
	"slices"
	"strings"
)

func main() {
	if slices.Contains(os.Args[1:], "--fail") {
		fmt.Fprintln(os.Stderr, "lockgen failed")
		os.Exit(1)
	}
	entries, err := os.ReadDir("deps")
	if err != nil {
		fmt.Fprintln(os.Stderr, "lockgen:", err)
		os.Exit(1)
	}
	lock := "# written by lockgen\n"
	for _, e := range entries {
		lock += strings.TrimSuffix(e.Name(), filepath.Ext(e.Name())) + "\n"
	}
	if err := os.WriteFile("deps.lock", []byte(lock), 0o644); err != nil {
		fmt.Fprintln(os.Stderr, "lockgen:", err)
		os.Exit(1)
	}
}
