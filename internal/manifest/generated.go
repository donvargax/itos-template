package manifest

// Generated is a file a command writes, from version 6: a lockfile above
// all, which no branch of the template can resolve when two features each
// change it. Path is the file in the render, relative to its top, written as
// a template_only path is (IsTreePath), and Run the words of the command
// that writes it, the program first, run in the render's top folder with no
// shell, as a check's are. A render keeps one side of a conflict in Path
// and runs Run once it is written.
type Generated struct {
	Path string `yaml:"path"`
	Run  Words  `yaml:"run"`
}

// GeneratedOf are the generated files of the combination c, in the order
// their commands run: the root's, then its stack's, then each of its
// features' in the manifest's order.
func (m *Manifest) GeneratedOf(c Combination) []Generated {
	return inCheckOrder(m, c, m.Generated, func(s Stack) []Generated { return s.Generated }, func(f Feature) []Generated { return f.Generated })
}

// checkGenerated refuses generated before version 6, a path that is not a
// path in a render, a command with no program, and a path that a
// combination's entries would list twice: one the root lists is listed
// nowhere else, one a stack lists is listed on none of its features, and no
// two features of a stack list the same path. Two stacks may each list the
// same path, as no combination holds both.
func (m *Manifest) checkGenerated(add func(string, ...any)) {
	each := func(where string, list []Generated) {
		if list != nil && m.Version < 6 {
			add("%s generated is a key of version 6: write version: 6", where)
		}
		for i, g := range list {
			if !IsTreePath(g.Path) {
				add("%s generated file %d is %q, not a path in the render: write it relative to its top, with /", where, i+1, g.Path)
			}
			if len(g.Run) == 0 || g.Run[0] == "" {
				add("%s generated file %s names no command: run is a list of words, the program first", where, g.Path)
			}
		}
	}
	each("the root's", m.Generated)
	for _, s := range m.Stacks {
		each("the stack "+s.Name+"'s", s.Generated)
	}
	for _, f := range m.Features {
		each("the feature "+f.Branch()+"'s", f.Generated)
	}
	reported := map[string]bool{}
	for _, s := range m.Stacks {
		listed := map[string]string{}
		list := func(where string, entries []Generated) {
			for _, g := range entries {
				first, again := listed[g.Path]
				if again && !reported[g.Path+" "+first+" "+where] {
					reported[g.Path+" "+first+" "+where] = true
					add("the generated file %s is listed by %s and by %s: a combination writes a file with one command, so list it once", g.Path, first, where)
				}
				if !again {
					listed[g.Path] = where
				}
			}
		}
		list("the root", m.Generated)
		list("the stack "+s.Name, s.Generated)
		for _, f := range m.Features {
			if f.Stack == s.Name {
				list("the feature "+f.Branch(), f.Generated)
			}
		}
	}
}
