// The steps of the generated files' scenarios (slice-22 and slice-23): the
// fixture "tangle" with generated deps, a template whose manifest lists
// deps.lock as a file the program lockgen writes, and lockgen itself, built
// by Go from testdata/lockgen so it runs on every system, windows included.
package features

import (
	"errors"
	"fmt"
	"os"
	"os/exec"
	"path/filepath"
	"runtime"
	"strings"
	"sync"

	"github.com/cucumber/godog"
	"go.yaml.in/yaml/v4"
)

func (w *world) generatedSteps(sc *godog.ScenarioContext) {
	const with = `^the template "([^"]*)" with generated deps`
	sc.Step(with+`$`, func(name string) error {
		return w.generatedTemplate(name, "", func(*yaml.Node) error { return nil })
	})
	sc.Step(with+` written by "([^"]*)"$`, func(name, command string) error {
		return w.generatedTemplate(name, fmt.Sprintf("written by %q", command), func(top *yaml.Node) error {
			return setGeneratedRun(top, "stacks", "go", strings.Fields(command))
		})
	})
	sc.Step(with+`, its feature "([^"]*)" listing "([^"]*)" written by "([^"]*)"$`, func(name, feature, path, command string) error {
		return w.generatedTemplate(name, fmt.Sprintf("its feature %s listing %q written by %q", feature, path, command), func(top *yaml.Node) error {
			list := mappingValue(top, "features")
			if list == nil {
				return errors.New("the manifest lists no features")
			}
			for _, f := range list.Content {
				if scalarValue(f, "name") == feature {
					f.Content = append(f.Content, scalar("generated"), generatedList(path, strings.Fields(command)))
					return nil
				}
			}
			return fmt.Errorf("the manifest has no feature %s", feature)
		})
	})
	sc.Step(with+`, its manifest of version 5$`, func(name string) error {
		return w.generatedTemplate(name, "its manifest of version 5", func(top *yaml.Node) error {
			version := mappingValue(top, "version")
			if version == nil {
				return errors.New("the manifest has no version")
			}
			*version = yaml.Node{Kind: yaml.ScalarNode, Tag: "!!int", Value: "5"}
			return nil
		})
	})
	sc.Step(with+`, its root listing "([^"]*)" too$`, func(name, path string) error {
		return w.generatedTemplate(name, fmt.Sprintf("its root listing %q too", path), func(top *yaml.Node) error {
			top.Content = append(top.Content, scalar("generated"), generatedList(path, []string{"lockgen"}))
			return nil
		})
	})

	const released = with + ` released as ` + versions + `, whose (v[0-9][^ ]*)'s go/b adds deps/delta\.txt`
	sc.Step(released+`$`, func(name, list, version string) error {
		return w.generatedReleased(name, list, version, "")
	})
	sc.Step(released+` and whose v[0-9][^ ]*'s manifest writes deps\.lock with "([^"]*)"$`, func(name, list, version, command string) error {
		return w.generatedReleased(name, list, version, command)
	})
	sc.Step(`^a project in "([^"]*)" made by new from the release "([^"]*)" with stack "([^"]*)", features `+versions+`, and a committed dependency deps/own\.txt$`, w.projectWithDependency)

	sc.Step(`^the file "([^"]*)" does not contain "([^"]*)"$`, func(file, text string) error {
		data, err := os.ReadFile(w.path(file))
		if err != nil {
			return fmt.Errorf("%v\n%s", err, w.report())
		}
		if strings.Contains(string(data), text) {
			return fmt.Errorf("%s contains %q:\n%s", file, text, data)
		}
		return nil
	})
}

// lockgen is the program the fixtures name, built once a run.
var (
	lockgenOnce sync.Once
	lockgenDir  string
	lockgenErr  error
)

// removeLockgen removes the folder lockgen was built in.
func removeLockgen() {
	if lockgenDir != "" {
		_ = os.RemoveAll(lockgenDir)
	}
}

// lockgenProgram is the file lockgen is built into, lockgen.exe on windows,
// where a program is found by its extension.
func lockgenProgram() string {
	name := "lockgen"
	if runtime.GOOS == "windows" {
		name += ".exe"
	}
	return filepath.Join(lockgenDir, name)
}

// useLockgen puts lockgen, built from testdata/lockgen, on the PATH of what
// the scenario runs.
func (w *world) useLockgen() error {
	lockgenOnce.Do(func() {
		if lockgenDir, lockgenErr = os.MkdirTemp("", "itos-template-features-lockgen-"); lockgenErr != nil {
			return
		}
		cmd := exec.Command("go", "build", "-o", lockgenProgram(), "./features/testdata/lockgen")
		cmd.Dir = w.root
		if out, err := cmd.CombinedOutput(); err != nil {
			lockgenErr = fmt.Errorf("building lockgen: %v\n%s", err, out)
		}
	})
	w.lockgen = lockgenErr == nil
	return lockgenErr
}

// generatedTemplate is the fixture template name in the variant "with
// generated deps" (testdata/<name>-generated), changed by change on its
// root's manifest, which what names in the template's key.
func (w *world) generatedTemplate(name, what string, change func(top *yaml.Node) error) error {
	if err := w.useLockgen(); err != nil {
		return err
	}
	key := name + " with generated deps"
	if what != "" {
		key += ", " + what
	}
	return w.useTemplate(key, func(dir string) error {
		if err := w.buildTemplate(w.generatedSrc(name), dir); err != nil {
			return err
		}
		if what == "" {
			return nil
		}
		return w.changeManifest(dir, key, change)
	})
}

// generatedSrc is the testdata folder of the fixture name's variant with
// generated deps.
func (w *world) generatedSrc(name string) string {
	return filepath.Join(w.root, "features", "testdata", name+"-generated")
}

// generatedList is a manifest's generated key's value: one file, its path
// and the words of the command that writes it.
func generatedList(path string, words []string) *yaml.Node {
	run := &yaml.Node{Kind: yaml.SequenceNode, Tag: "!!seq", Style: yaml.FlowStyle}
	for _, word := range words {
		run.Content = append(run.Content, scalar(word))
	}
	entry := &yaml.Node{Kind: yaml.MappingNode, Tag: "!!map", Content: []*yaml.Node{
		scalar("path"), scalar(path), scalar("run"), run,
	}}
	return &yaml.Node{Kind: yaml.SequenceNode, Tag: "!!seq", Content: []*yaml.Node{entry}}
}

// setGeneratedRun gives the first generated file of the stack or feature
// named name, in the manifest's list key (stacks or features), the command
// words.
func setGeneratedRun(top *yaml.Node, key, name string, words []string) error {
	list := mappingValue(top, key)
	if list == nil {
		return fmt.Errorf("the manifest lists no %s", key)
	}
	for _, item := range list.Content {
		if scalarValue(item, "name") != name {
			continue
		}
		generated := mappingValue(item, "generated")
		if generated == nil || len(generated.Content) == 0 {
			return fmt.Errorf("%s lists no generated file", name)
		}
		run := mappingValue(generated.Content[0], "run")
		if run == nil {
			return fmt.Errorf("%s's generated file has no command", name)
		}
		*run = *generatedList("", words).Content[0].Content[3]
		return nil
	}
	return fmt.Errorf("the manifest has no %s %s", key, name)
}

// generatedReleased is the fixture template name in the variant with
// generated deps, released as each of list's versions, whose release
// version's go/b adds the dependency deps/delta.txt, deps.lock written
// again as lockgen would on that branch, and, when command is given, whose
// manifest writes deps.lock with the words of command.
func (w *world) generatedReleased(name, list, version, command string) error {
	if err := w.useLockgen(); err != nil {
		return err
	}
	versions := quotedList(list)
	key := fmt.Sprintf("%s with generated deps released as %q, whose %s's go/b adds deps/delta.txt", name, versions, version)
	if command != "" {
		key += fmt.Sprintf(" and whose manifest writes deps.lock with %q", command)
	}
	return w.useTemplate(key, func(dir string) error {
		src := w.generatedSrc(name)
		if err := w.buildTemplate(src, dir); err != nil {
			return err
		}
		return w.releaseChanging(src, dir, versions, map[string]func(string) error{version: func(dir string) error {
			if err := w.gitIn(dir, "checkout", "-q", "go/b"); err != nil {
				return err
			}
			if err := writeFile(filepath.Join(dir, "deps", "delta.txt"), "delta\n"); err != nil {
				return err
			}
			if err := writeFile(filepath.Join(dir, "deps.lock"), "# written by lockgen\nbase\nbeta\ndelta\n"); err != nil {
				return err
			}
			if err := w.gitIn(dir, "add", "--", "deps/delta.txt", "deps.lock"); err != nil {
				return err
			}
			if err := w.gitIn(dir, "commit", "-q", "-m", "Add the dependency delta"); err != nil {
				return err
			}
			if err := w.gitIn(dir, "checkout", "-q", "main"); err != nil {
				return err
			}
			if command == "" {
				return nil
			}
			if err := rewriteManifest(dir, func(top *yaml.Node) error {
				return setGeneratedRun(top, "stacks", "go", strings.Fields(command))
			}); err != nil {
				return err
			}
			return w.gitIn(dir, "commit", "-q", "-a", "-m", "Write deps.lock with "+command)
		}})
	})
}

// projectWithDependency is the project dir made by new from the release
// version with the stack and the features, as madeByNew makes it, then a
// dependency of its own, deps/own.txt, deps.lock written again by lockgen,
// committed.
func (w *world) projectWithDependency(dir, version, stack, features string) error {
	if err := w.madeByNew(dir, version, stack, strings.Join(quotedList(features), ","), "blue-fox"); err != nil {
		return err
	}
	project := w.path(dir)
	if err := writeFile(filepath.Join(project, "deps", "own.txt"), "own\n"); err != nil {
		return err
	}
	cmd := exec.Command(lockgenProgram())
	cmd.Dir = project
	cmd.Env = w.env()
	if out, err := cmd.CombinedOutput(); err != nil {
		return fmt.Errorf("lockgen: %v\n%s", err, out)
	}
	if err := w.gitIn(project, "add", "--", "deps/own.txt", "deps.lock"); err != nil {
		return err
	}
	return w.commit(dir, "Add the dependency own")
}
