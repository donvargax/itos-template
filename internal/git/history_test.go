package git

import (
	"path/filepath"
	"slices"
	"strings"
	"testing"
)

// The scenarios release histories of one-file commits; a rename, a merge and
// a commit of no file are read here.
func TestHistoryGivesEachCommitsMessageAndThePathsItChanges(t *testing.T) {
	dir := template(t)
	git(t, dir, "mv", "README.md", "read me.md")
	git(t, dir, "commit", "-q", "-m", "docs: rename\n\nIts body.")
	git(t, dir, "merge", "-q", "--no-edit", "stack/go")
	git(t, dir, "commit", "-q", "--allow-empty", "-m", "chore: nothing")
	r, err := Clone(dir, filepath.Join(t.TempDir(), "clone"))
	if err != nil {
		t.Fatal(err)
	}
	commits, err := r.History("refs/heads/main", []string{"refs/heads/stack/go"})
	if err != nil {
		t.Fatal(err)
	}
	var got []string
	for _, c := range commits {
		slices.Sort(c.Paths)
		got = append(got, strings.TrimSpace(c.Message)+" | "+strings.Join(c.Paths, ","))
	}
	want := []string{"chore: nothing | ", "Merge branch 'stack/go' | ", "docs: rename\n\nIts body. | README.md,read me.md"}
	if !slices.Equal(got, want) {
		t.Errorf("History gave %q, not %q", got, want)
	}
	if all, err := r.History("refs/heads/main", nil); err != nil || len(all) != 5 || !slices.Equal(all[4].Paths, []string{"README.md"}) {
		t.Errorf("the whole history, the first commit's files too, is %+v, %v", all, err)
	}
	if commits, err := r.History("refs/heads/nosuch", nil); err == nil {
		t.Errorf("the history of no commit is %+v", commits)
	}
}
