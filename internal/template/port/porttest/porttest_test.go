package porttest

import (
	"errors"
	"slices"
	"testing"
	"testing/fstest"

	"github.com/donvargax/itos-template/internal/template/port"
)

// The fake answers as git does where the domain's tests never ask: a
// commit no branch or tag has, and a commit's ancestry of itself.
func TestRepositoryAnswersAsGitDoes(t *testing.T) {
	r := &Repository{Root: "main", Branches: map[string]fstest.MapFS{"main": {}}, Tagged: map[string]Tag{"main/v1": {Tree: fstest.MapFS{}, On: "main"}}}
	if _, ok, err := r.File("commit of nosuch", "x"); err == nil || ok {
		t.Errorf("File of no commit gave %v, %v", ok, err)
	}
	for _, c := range [][2]string{{"commit of nosuch", "commit of main"}, {"tag main/v1", "commit of nosuch"}} {
		if is, err := r.IsAncestor(c[0], c[1]); err == nil || is {
			t.Errorf("IsAncestor(%s, %s) = %v, %v", c[0], c[1], is, err)
		}
	}
	if is, err := r.IsAncestor("commit of main", "commit of main"); err != nil || !is {
		t.Errorf("a commit is not its own ancestor: %v, %v", is, err)
	}
	if is, _ := r.IsAncestor("tag main/v1", "commit of main"); !is {
		t.Error("a tag on main is not an ancestor of main's head")
	}
}

// A release's tags are told complete by the fake's ancestry, which the
// domain's tests of releases rely on: a tag is an ancestor of the head of
// the branch it is on alone, and a tag on no branch of no head.
func TestRepositoryTellsATagOnABranchFromOneOnAnother(t *testing.T) {
	r := &Repository{
		Root:     "main",
		Branches: map[string]fstest.MapFS{"main": {}, "py": {}},
		Tagged:   map[string]Tag{"py/v1": {Tree: fstest.MapFS{}, On: "py"}, "loose": {Tree: fstest.MapFS{}}},
	}
	for _, c := range [][2]string{{"tag py/v1", "commit of main"}, {"tag loose", "commit of main"}, {"tag loose", "commit of py"}} {
		if is, err := r.IsAncestor(c[0], c[1]); err != nil || is {
			t.Errorf("IsAncestor(%s, %s) = %v, %v", c[0], c[1], is, err)
		}
	}
	if is, err := r.IsAncestor("tag py/v1", "commit of py"); err != nil || !is {
		t.Errorf("a tag on py is not an ancestor of py's head: %v, %v", is, err)
	}
}

// What new and adopt are told of a project's folder, which the domain's
// tests of a folder they refuse rely on: a file, nothing, an empty folder
// or one with files in it.
func TestDiskLooksAtAFolder(t *testing.T) {
	d := NewDisk()
	d.Files["file"] = true
	d.Folders["empty"] = map[string]port.File{}
	d.Folders["full"] = map[string]port.File{"a": {Path: "a"}}
	for folder, want := range map[string]port.Contents{"file": port.NotFolder, "gone": port.Missing, "empty": port.Empty, "full": port.Full} {
		if got, err := d.Look(folder); err != nil || got != want {
			t.Errorf("Look(%s) = %v, %v, want %v", folder, got, err, want)
		}
	}
}

func files(pairs ...string) []port.File {
	var list []port.File
	for i := 0; i+1 < len(pairs); i += 2 {
		list = append(list, port.File{Path: pairs[i], Mode: 0o644, Data: []byte(pairs[i+1])})
	}
	return list
}

// The fake merges each path as a whole file: the side that changed it wins,
// a change both made alike is one, and changes unlike conflict, HEAD's side
// left in the tree, or the target's when HEAD removed it.
func TestProjectMergesEachPathAsAWholeFile(t *testing.T) {
	p := &Project{Head: map[string]port.File{}}
	for _, f := range files("ours", "ours\n", "theirs", "base\n", "both", "alike\n", "clash", "ours\n", "kept", "base\n", "gone", "base\n", "added", "ours\n") {
		p.Head[f.Path] = f
	}
	exec := port.File{Path: "mode", Mode: 0o755, Data: []byte("base\n")}
	p.Head["mode"] = exec
	base := files("ours", "base\n", "theirs", "base\n", "both", "base\n", "clash", "base\n", "kept", "base\n", "gone", "base\n", "deleted", "base\n", "mode", "base\n", "dropped", "base\n")
	target := files("ours", "base\n", "theirs", "theirs\n", "both", "alike\n", "clash", "theirs\n", "kept", "base\n", "new", "theirs\n", "deleted", "theirs\n", "mode", "base\n")
	labels := port.Labels{Base: "template v1.0.0", Target: "template v1.1.0"}
	m, err := p.Merge(base, target, labels)
	if err != nil {
		t.Fatal(err)
	}
	if p.Labels != labels {
		t.Errorf("the labels kept are %+v", p.Labels)
	}
	want := map[string]string{"ours": "ours\n", "theirs": "theirs\n", "both": "alike\n", "clash": "ours\n", "kept": "base\n", "added": "ours\n", "new": "theirs\n", "deleted": "theirs\n", "mode": "base\n"}
	if len(p.Tree) != len(want) {
		t.Errorf("the tree holds %d files, not %d: %v", len(p.Tree), len(want), p.Tree)
	}
	for path, data := range want {
		if string(p.Tree[path].Data) != data {
			t.Errorf("the tree's %s holds %q, not %q", path, p.Tree[path].Data, data)
		}
	}
	if p.Tree["mode"].Mode != 0o755 {
		t.Error("a mode only HEAD changed is not kept")
	}
	if !slices.Equal(m.Conflicts, []port.Unmerged{{Path: "clash"}, {Path: "deleted"}}) {
		t.Errorf("the conflicts are %v", m.Conflicts)
	}
	stages := p.Stages["deleted"]
	if string(stages[0].Data) != "base\n" || stages[1] != nil || string(stages[2].Data) != "theirs\n" {
		t.Errorf("deleted's stages are %v", stages)
	}
	wantChanges := []port.Change{
		{Path: "deleted", Kind: port.Added}, {Path: "gone", Kind: port.Removed},
		{Path: "new", Kind: port.Added}, {Path: "theirs", Kind: port.Modified},
	}
	if !slices.Equal(m.Changes, wantChanges) {
		t.Errorf("the changes are %v, not %v", m.Changes, wantChanges)
	}
	if p.Merges != 1 {
		t.Errorf("%d merges counted", p.Merges)
	}
}

func TestProjectReadsHeadAndFailsAsToldTo(t *testing.T) {
	state := port.CheckoutState{Repository: true, Top: "/made"}
	p := &Project{State: state, Head: map[string]port.File{"a": {Path: "a", Data: []byte("a\n")}}}
	if got, err := p.Look(); err != nil || got.Top != "/made" {
		t.Errorf("Look = %v, %v", got, err)
	}
	if data, ok, err := p.Committed("a"); err != nil || !ok || string(data) != "a\n" {
		t.Errorf("Committed(a) = %q, %v, %v", data, ok, err)
	}
	if _, ok, err := p.Committed("b"); err != nil || ok {
		t.Errorf("Committed(b) = %v, %v", ok, err)
	}
	p.Fail = errors.New("broken")
	if _, ok, err := p.Committed("a"); err != p.Fail || ok {
		t.Errorf("Committed of a broken HEAD = %v", err)
	}
	if _, err := p.Merge(nil, nil, port.Labels{}); err != p.Fail || p.Merges != 0 {
		t.Errorf("Merge into a broken HEAD = %v, %d merges", err, p.Merges)
	}
}

// The domain reads no answer IsAncestor gives with an error, so the fake's
// failure is held here: no ancestry claimed, as git claims none.
func TestTaggerFailsAsToldTo(t *testing.T) {
	broken := errors.New("git broke")
	tg := &Tagger{Parents: map[string]string{"b": "a"}, Fails: map[string]error{"IsAncestor": broken}}
	if is, err := tg.IsAncestor("a", "b"); is || !errors.Is(err, broken) {
		t.Errorf("a failing IsAncestor gives %v, %v", is, err)
	}
	tg.Fails = nil
	if is, err := tg.IsAncestor("a", "b"); !is || err != nil {
		t.Errorf("IsAncestor(a, b) = %v, %v", is, err)
	}
	if is, err := tg.IsAncestor("b", "a"); is || err != nil {
		t.Errorf("IsAncestor(b, a) = %v, %v: a child is no ancestor", is, err)
	}
}

// A Clone that fails to read its history says no commit is an ancestor,
// as a git that cannot be read answers nothing.
func TestCloneFailingToReadItsHistoryFindsNoAncestor(t *testing.T) {
	broken := errors.New("git broke")
	c := &Clone{Fails: map[string]error{"IsAncestor": broken}}
	if is, err := c.IsAncestor("a", "a"); is || !errors.Is(err, broken) {
		t.Errorf("IsAncestor failing = %v, %v", is, err)
	}
}

// A merge keeps, in a generated file, the side the earlier commits hold.
func TestRepositoryMergeKeepsTheMergedSideOfAGeneratedFileOnly(t *testing.T) {
	r := &Repository{Root: "main", Branches: map[string]fstest.MapFS{
		"main": {"a.lock": {Data: []byte("main\n")}, "b.txt": {Data: []byte("main\n")}},
		"a":    {"a.lock": {Data: []byte("a\n")}, "b.txt": {Data: []byte("main\n")}},
		"b":    {"a.lock": {Data: []byte("b\n")}, "b.txt": {Data: []byte("b\n")}},
	}}
	_, err := r.Merge([]string{"commit of a", "commit of b"}, []string{"a.lock"})
	var conflict *port.Conflict
	if !errors.As(err, &conflict) || !slices.Equal(conflict.Paths, []string{"b.txt"}) {
		t.Fatalf("Merge = %v", err)
	}
	r.Branches["b"]["b.txt"] = &fstest.MapFile{Data: []byte("main\n")}
	files, err := r.Merge([]string{"commit of a", "commit of b"}, []string{"a.lock"})
	if err != nil || string(files[0].Data) != "a\n" {
		t.Errorf("Merge = %v, %v", files, err)
	}
}

// A history is read newest first, a tag's up to where it was cut, and a
// commit that is none is refused, as git refuses it.
func TestRepositoryReadsAHistoryAsGitDoes(t *testing.T) {
	a, b := port.Commit{Message: "a"}, port.Commit{Message: "b"}
	r := &Repository{
		Branches: map[string]fstest.MapFS{"main": {}},
		Tagged:   map[string]Tag{"main/v1": {Tree: fstest.MapFS{}, On: "main", At: 1}},
		Logs:     map[string][]port.Commit{"main": {a, b}},
	}
	for _, c := range []struct {
		head    string
		without []string
		want    []string
	}{
		{"commit of main", nil, []string{"b", "a"}},
		{"commit of main", []string{"tag main/v1"}, []string{"b"}},
		{"tag main/v1", nil, []string{"a"}},
	} {
		commits, err := r.History(c.head, c.without)
		var got []string
		for _, commit := range commits {
			got = append(got, commit.Message)
		}
		if err != nil || !slices.Equal(got, c.want) {
			t.Errorf("History(%s, %v) = %v, %v", c.head, c.without, got, err)
		}
	}
	if _, err := r.History("commit of nosuch", nil); err == nil {
		t.Error("the history of no commit is read")
	}
	if _, err := r.History("commit of main", []string{"commit of nosuch"}); err == nil {
		t.Error("the history without no commit is read")
	}
	broken := errors.New("broke")
	r.Fails = map[string]error{"History": broken}
	if _, err := r.History("commit of main", nil); !errors.Is(err, broken) {
		t.Errorf("a failing History gives %v", err)
	}
}
