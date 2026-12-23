package releasing

import (
	"strconv"
	"strings"

	"golang.org/x/mod/semver"

	"github.com/donvargax/itos-template/internal/release"
	"github.com/donvargax/itos-template/internal/template"
)

// Bump is how far a release's version moves from the last one's, the larger
// the further.
type Bump int

// The bumps.
const (
	Patch Bump = iota + 1
	Minor
	Major
)

// String is the bump's name.
func (b Bump) String() string { return [...]string{"no", "patch", "minor", "major"}[b] }

// Choice is the version of a release given none, and why: the first branch,
// in the order the manifest lists them, that calls for the largest bump, the
// header of its newest commit calling for it, and the release counted from,
// "" for none.
type Choice struct {
	Version string
	Bump    Bump
	Branch  string
	Commit  string
	Since   string
}

// choose is the one version every branch of t is released as after its
// newest release (decision 36), v0.0.0 with none, or nil when no branch has
// changed anything a made project holds since. A branch calls for a minor
// for a feat, a patch for any other commit, and for a breaking change a
// major, or before v1 a minor: only a version given takes a template to v1.
func choose(t *template.Template) (*Choice, error) {
	last, err := t.Newest()
	if err != nil {
		return nil, err
	}
	since, base := "", "v0.0.0"
	if last != nil {
		since, base = last.Version, semver.Canonical(last.Version)
	}
	var numbers [3]int
	for i, n := range strings.SplitN(strings.TrimPrefix(base, "v"), ".", len(numbers)) {
		if numbers[i], err = strconv.Atoi(n); err != nil {
			return nil, err
		}
	}
	var c *Choice
	for _, b := range t.Branches() {
		commits, err := t.Changes(b, last)
		if err != nil {
			return nil, err
		}
		for _, commit := range commits {
			bump := Patch
			switch {
			case release.Breaking(commit.Message) && numbers[0] > 0:
				bump = Major
			case release.Breaking(commit.Message), release.Type(commit.Message) == "feat":
				bump = Minor
			}
			if c == nil || bump > c.Bump {
				header, _, _ := strings.Cut(strings.TrimSpace(commit.Message), "\n")
				c = &Choice{Bump: bump, Branch: b, Commit: header, Since: since}
			}
		}
	}
	if c == nil {
		return nil, nil
	}
	switch c.Bump {
	case Major:
		numbers = [3]int{numbers[0] + 1, 0, 0}
	case Minor:
		numbers = [3]int{numbers[0], numbers[1] + 1, 0}
	case Patch:
		numbers[2]++
	}
	c.Version = "v" + strconv.Itoa(numbers[0]) + "." + strconv.Itoa(numbers[1]) + "." + strconv.Itoa(numbers[2])
	return c, nil
}
