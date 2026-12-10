package manifest

import (
	"errors"
	"slices"
	"strings"
	"testing"
)

// Version 6 adds generated, on the top, on each stack and on each feature:
// each a path and the command that writes it, read as written.
func TestParseReadsGeneratedFromVersion6(t *testing.T) {
	m, err := Parse([]byte(`version: 6
generated: [{path: root.lock, run: [root-gen]}]
stacks: [{name: go, generated: [{path: go.lock, run: [go, mod, tidy]}]}]
features: [{name: cli, stack: go, generated: [{path: cli.lock, run: [cli-gen, --flag]}]}]
`))
	if err != nil {
		t.Fatal(err)
	}
	c := Combination{Stack: m.Stacks[0], Features: m.Features}
	var got []string
	for _, g := range m.GeneratedOf(c) {
		got = append(got, g.Path+": "+g.Run.String())
	}
	want := []string{"root.lock: root-gen", "go.lock: go mod tidy", "cli.lock: cli-gen --flag"}
	if !slices.Equal(got, want) {
		t.Errorf("the generated files, in the order their commands run, are %q, not %q", got, want)
	}
	if plain := acme(t); plain.GeneratedOf(Combination{Stack: plain.Stacks[0]}) != nil {
		t.Error("acme, which lists no generated file, lists one")
	}
}

func TestParseSaysGeneratedIsOfVersion6(t *testing.T) {
	_, err := Parse([]byte("version: 5\ngenerated: [{path: a, run: [b]}]\nstacks: [{name: go, generated: []}]\nfeatures: [{name: cli, stack: go, generated: [{path: c, run: [d]}]}]\n"))
	var invalid *Invalid
	want := []string{
		"the root's generated is a key of version 6: write version: 6",
		"the stack go's generated is a key of version 6: write version: 6",
		"the feature go/cli's generated is a key of version 6: write version: 6",
	}
	if !errors.As(err, &invalid) || !slices.Equal(invalid.Problems, want) {
		t.Errorf("Parse = %v", err)
	}
}

func TestParseRefusesAGeneratedFileThatIsNoPathOrHasNoCommand(t *testing.T) {
	_, err := Parse([]byte("version: 6\nstacks: [{name: go, generated: [{path: ../x, run: [a]}, {path: y, run: []}, {path: z, run: ['']}]}]\n"))
	var invalid *Invalid
	want := []string{
		`the stack go's generated file 1 is "../x", not a path in the render: write it relative to its top, with /`,
		"the stack go's generated file y names no command: run is a list of words, the program first",
		"the stack go's generated file z names no command: run is a list of words, the program first",
	}
	if !errors.As(err, &invalid) || !slices.Equal(invalid.Problems, want) {
		t.Errorf("Parse = %v", err)
	}
}

// A combination writes a file with one command: the root's, the stack's and
// each feature's of one stack share no path; two stacks may share one.
func TestParseRefusesAPathAGenerationListsTwiceButNotOneTwoStacksShare(t *testing.T) {
	for name, text := range map[string]string{
		"the root and a stack":    "version: 6\ngenerated: [{path: a.lock, run: [x]}]\nstacks: [{name: go, generated: [{path: a.lock, run: [x]}]}]\n",
		"a stack and its feature": "version: 6\nstacks: [{name: go, generated: [{path: a.lock, run: [x]}]}]\nfeatures: [{name: cli, stack: go, generated: [{path: a.lock, run: [x]}]}]\n",
		"two features of a stack": "version: 6\nstacks: [{name: go}]\nfeatures: [{name: a, stack: go, generated: [{path: a.lock, run: [x]}]}, {name: b, stack: go, generated: [{path: a.lock, run: [y]}]}]\n",
		"one list twice":          "version: 6\nstacks: [{name: go, generated: [{path: a.lock, run: [x]}, {path: a.lock, run: [y]}]}]\n",
	} {
		_, err := Parse([]byte(text))
		var invalid *Invalid
		if !errors.As(err, &invalid) || len(invalid.Problems) != 1 || !strings.Contains(invalid.Problems[0], "the generated file a.lock is listed by") {
			t.Errorf("%s: Parse = %v", name, err)
		}
	}
	// Each stack lists the path once, and a feature of another stack too.
	if _, err := Parse([]byte("version: 6\nstacks: [{name: go, generated: [{path: a.lock, run: [x]}]}, {name: py, generated: [{path: a.lock, run: [y]}]}]\nfeatures: [{name: cli, stack: py}]\n")); err != nil {
		t.Errorf("two stacks listing one path: %v", err)
	}
}
