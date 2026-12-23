package releasing

import (
	"errors"
	"maps"
	"slices"
	"strings"
	"testing"
	"testing/fstest"

	"github.com/donvargax/itos-template/internal/manifest"
	"github.com/donvargax/itos-template/internal/template/port"
	"github.com/donvargax/itos-template/internal/template/port/porttest"
)

// commit is a commit changing path.
func commit(message, path string) port.Commit {
	return port.Commit{Message: message, Paths: []string{path}}
}

// releasedAcme is acme keeping ci.yml to the template, every branch holding
// one released commit, tagged version on each of branches.
func releasedAcme(version string, branches ...string) *porttest.Repository {
	repo := acme("extra.txt")
	for _, tree := range repo.Branches {
		tree[manifest.File] = &fstest.MapFile{Data: append(slices.Clone(tree[manifest.File].Data), "template_only:\n  - ci.yml\n"...)}
	}
	repo.Logs = map[string][]port.Commit{}
	for _, b := range listed {
		repo.Logs[b] = []port.Commit{commit("feat!: start "+b, "start "+b)}
	}
	for _, b := range branches {
		repo.Tagged[b+"/"+version] = porttest.Tag{Tree: repo.Branches[b], On: b, At: 1}
	}
	return repo
}

// planned is the plan of a release of repo given no version.
func planned(t *testing.T, repo *porttest.Repository) (*Plan, error) {
	t.Helper()
	return here(t, published(), "").Plan(opened(t, repo))
}

func TestPlanChoosesTheLargestBumpAnyBranchCallsForSinceItsTag(t *testing.T) {
	for _, c := range []struct {
		last, message string
		next          string
		bump          Bump
	}{
		{"v1.2.3", "docs: explain", "v1.2.4", Patch},
		{"v1.2.3", "Merge the root", "v1.2.4", Patch},
		{"v1.2.3", "feat: add", "v1.3.0", Minor},
		{"v0.2.3", "fix!: change", "v0.3.0", Minor},
		{"v1.2.3", "fix: change\n\nBREAKING CHANGE: all of it", "v2.0.0", Major},
	} {
		repo := releasedAcme(c.last, listed...)
		repo.Logs["main"] = append(repo.Logs["main"], commit("fix: first", "a"), commit("ci!: template only", "ci.yml"))
		repo.Logs["stack/sh"] = append(repo.Logs["stack/sh"], commit(c.message, "b"), commit("feat!: the manifest", manifest.File))
		p, err := planned(t, repo)
		if err != nil {
			t.Fatal(err)
		}
		// A patch is the root's fix first: the first branch listed decides a tie.
		branch, header := "stack/sh", c.message
		if c.bump == Patch {
			branch, header = "main", "fix: first"
		}
		header, _, _ = strings.Cut(header, "\n")
		want := Choice{Version: c.next, Bump: c.bump, Branch: branch, Commit: header, Since: c.last}
		if p.Choice == nil || *p.Choice != want || p.Version() != c.next || p.Nothing() {
			t.Errorf("after %s, %q chooses %+v, not %+v", c.last, c.message, p.Choice, want)
		}
		if len(p.tags) != len(listed) || p.tags[2].Name != "sh/extra/"+c.next {
			t.Errorf("the plan tags %+v", p.tags)
		}
	}
}

func TestPlanCountsAllTheHistoryWithNoReleaseFromZero(t *testing.T) {
	repo := releasedAcme("v1.0.0")
	p, err := planned(t, repo)
	if err != nil {
		t.Fatal(err)
	}
	if want := (Choice{Version: "v0.1.0", Bump: Minor, Branch: "main", Commit: "feat!: start main"}); p.Choice == nil || *p.Choice != want {
		t.Errorf("the first release is %+v", p.Choice)
	}
}

// A branch the release did not tag is counted from what the release does not
// hold.
func TestPlanCountsABranchTheReleaseLacksFromTheReleaseOn(t *testing.T) {
	repo := releasedAcme("v1.0.0", "main", "stack/sh")
	released := maps.Clone(repo.Branches["main"])
	released[manifest.File] = &fstest.MapFile{Data: []byte("version: 2\nstacks:\n  - name: sh\nquestions:\n  - name: name\n    literal: acme-widget\n    question: Name?\n")}
	repo.Tagged["main/v1.0.0"] = porttest.Tag{Tree: released, On: "main", At: 1}
	repo.Logs["sh/extra"] = []port.Commit{repo.Logs["main"][0], repo.Logs["stack/sh"][0], commit("fix: extra", "c")}
	p, err := planned(t, repo)
	if err != nil {
		t.Fatal(err)
	}
	if p.Choice == nil || p.Choice.Version != "v1.0.1" || p.Choice.Branch != "sh/extra" {
		t.Errorf("the branch new since the release chooses %+v", p.Choice)
	}
}

func TestPlanWithOnlyTemplateOnlyChangesHasNothingToRelease(t *testing.T) {
	repo := releasedAcme("v1.2.3", listed...)
	repo.Logs["main"] = append(repo.Logs["main"], commit("feat: build", "ci.yml"))
	p, err := planned(t, repo)
	if err != nil {
		t.Fatal(err)
	}
	if !p.Nothing() || p.Choice != nil || p.Version() != "" || len(p.tags) != 0 {
		t.Errorf("the plan is %+v", p)
	}
}

func TestPlanRefusesAChosenVersionABranchCarries(t *testing.T) {
	repo := releasedAcme("v1.2.3", listed...)
	repo.Logs["main"] = append(repo.Logs["main"], commit("fix: it", "a"))
	repo.Tagged["main/v1.2.4"] = porttest.Tag{Tree: repo.Branches["main"], On: "main", At: 2}
	var used *Used
	if p, err := planned(t, repo); p != nil || !errors.As(err, &used) || !slices.Equal(used.Tags, []string{"main/v1.2.4"}) {
		t.Errorf("a version a branch carries gives %+v, %v", p, err)
	}
}

func TestPlanCannotChooseFromARepositoryItCannotRead(t *testing.T) {
	broken := errors.New("git broke")
	noTags := releasedAcme("v1.0.0", listed...)
	noTags.NoTags = broken
	noHistory := releasedAcme("v1.0.0", listed...)
	noHistory.Fails = map[string]error{"History": broken}
	for _, repo := range []*porttest.Repository{noTags, noHistory} {
		if p, err := planned(t, repo); p != nil || !errors.Is(err, broken) {
			t.Errorf("an unreadable repository gives %+v, %v", p, err)
		}
	}
	huge := releasedAcme("v99999999999999999999.0.0", listed...)
	if p, err := planned(t, huge); p != nil || err == nil {
		t.Errorf("a release no number holds gives %+v, %v", p, err)
	}
}

func TestBumpsAreNamed(t *testing.T) {
	for bump, name := range map[Bump]string{Patch: "patch", Minor: "minor", Major: "major"} {
		if bump.String() != name {
			t.Errorf("%d is %s", bump, bump)
		}
	}
}
