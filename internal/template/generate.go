package template

import (
	"github.com/donvargax/itos-template/internal/manifest"
	"github.com/donvargax/itos-template/internal/render"
	"github.com/donvargax/itos-template/internal/template/port"
)

// Command is the command of a generated file (manifest.Generated): the
// file's path in the render, as the answers name it, and the words that
// write it, the literals replaced as a check's words are.
type Command struct {
	Path  string
	Words manifest.Words
}

// Generating is how a render runs its generated files' commands: Run runs
// each, and Running, when it is set, is told of each before it runs, so
// nothing of the template's runs unseen (decision 7).
type Generating struct {
	Run     port.Runner
	Running func(Command)
}

// Commands are the commands of the generated files of the combination c, in
// the order they run (manifest.GeneratedOf).
func (t *Template) Commands(c manifest.Combination, answers manifest.Answers) []Command {
	r := render.NewReplacer(t.Manifest.Replacements(answers))
	var commands []Command
	for _, g := range t.Manifest.GeneratedOf(c) {
		commands = append(commands, Command{Path: r.Text(g.Path), Words: replaced(r, g.Run)})
	}
	return commands
}

// Generate runs commands in dir, in order, with run, telling running, when it
// is set, of each before it runs. The first that cannot start or exits other
// than 0 stops them, a *GenerateFailed.
func Generate(dir string, commands []Command, run port.Runner, running func(Command)) error {
	for _, c := range commands {
		if running != nil {
			running(c)
		}
		if output, ok := run.Run(dir, c.Words); !ok {
			return &GenerateFailed{Path: c.Path, Command: c.Words, Output: output}
		}
	}
	return nil
}
