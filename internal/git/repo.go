package git

import (
	"bufio"
	"errors"
	"fmt"
	"io"
	"io/fs"
	"os"
	"path/filepath"
	"slices"
	"strconv"
	"strings"

	"github.com/donvargax/itos-template/internal/template/port"
)

// Repo is a template cloned bare into a folder of its own: the template's
// port.Repository.
//
// The template is cloned bare and merged with git merge-tree, so no working
// tree is checked out and nothing of the person's git config (core.autocrlf,
// filters) changes a byte: a render is read from the merged tree's blobs,
// and is the same on every system and every machine, as an update needs it
// (decision 3).
type Repo struct {
	dir    string
	noRoot bool // a copy CloneHere made of a checkout naming no root branch
}

var _ port.Repository = (*Repo)(nil)

// Clone clones the template name, anything git clone takes, bare into dir,
// which must not exist. A failure is an *Unreachable, or a *Missing when git
// cannot be run.
func Clone(name, dir string) (*Repo, error) {
	if _, err := run("", "clone", "--bare", "--quiet", "--", name, dir); err != nil {
		return nil, unreachable(name, err)
	}
	return &Repo{dir: dir}, nil
}

// unreachable is err, a git command reaching the template name that failed,
// as an *Unreachable; any other error as it is.
func unreachable(name string, err error) error {
	var failed *Failed
	if errors.As(err, &failed) {
		return &Unreachable{Name: name, Err: failed}
	}
	return err
}

func (r *Repo) git(args ...string) (string, error) {
	out, err := run(r.dir, args...)
	return strings.TrimSpace(string(out)), err
}

// DefaultBranch is the branch the template's HEAD names: its root branch.
func (r *Repo) DefaultBranch() (string, error) {
	if r.noRoot {
		return "", errNoRoot
	}
	return r.git("symbolic-ref", "--short", "HEAD")
}

// errNoRoot is a template whose HEAD names no branch.
var errNoRoot = errors.New("the template's HEAD names no branch")

// Commit is the commit a branch is at, and false when the template has no
// such branch.
func (r *Repo) Commit(branch string) (string, bool, error) {
	sha, err := r.git("rev-parse", "--verify", "--quiet", "refs/heads/"+branch+"^{commit}")
	if err != nil {
		if exitCode(err) == 1 {
			return "", false, nil
		}
		return "", false, err
	}
	return sha, true, nil
}

// File is a file's contents at a commit, and false when it has no such
// file.
func (r *Repo) File(commit, path string) ([]byte, bool, error) {
	out, err := run(r.dir, "cat-file", "blob", commit+":"+path)
	if err != nil {
		if exitCode(err) == 128 {
			return nil, false, nil
		}
		return nil, false, err
	}
	return out, true, nil
}

// identity is who the merge commits a render makes are by: commits of the
// clone, never the made project's.
var identity = []string{
	"GIT_AUTHOR_NAME=itos-template", "GIT_AUTHOR_EMAIL=itos-template@localhost",
	"GIT_COMMITTER_NAME=itos-template", "GIT_COMMITTER_EMAIL=itos-template@localhost",
}

// Merge merges each of commits after the first, in order, into the first,
// as git merge does, and returns the merged tree's files, every file's
// contents read by one git cat-file. Each merge after the first is made
// from a commit of the one before, so git finds each merge's base as it
// would in a working tree. A merge whose conflicts are all in the paths
// generated lists keeps, in each, the side already merged, the commits
// before it; any other conflict is a *port.Conflict, naming the paths
// that are not generated ones.
func (r *Repo) Merge(commits, generated []string) ([]port.File, error) {
	commit := commits[0]
	tree, err := r.git("rev-parse", commit+"^{tree}")
	if err != nil {
		return nil, err
	}
	for i, next := range commits[1:] {
		out, err := run(r.dir, "merge-tree", "--write-tree", "--name-only", "--no-messages", commit, next)
		if exitCode(err) == 1 {
			lines := strings.Split(strings.TrimSpace(string(out)), "\n")
			var kept []string
			for _, path := range lines[1:] {
				if !slices.Contains(generated, path) {
					kept = append(kept, path)
				}
			}
			if len(kept) > 0 {
				return nil, &port.Conflict{At: i + 1, Paths: kept}
			}
			tree, err = r.keep(lines[0], commit, lines[1:])
		} else if err == nil {
			tree, _, _ = strings.Cut(strings.TrimSpace(string(out)), "\n")
		}
		if err != nil {
			return nil, err
		}
		merged, err := command{dir: r.dir, env: identity}.output("commit-tree", tree, "-p", commit, "-p", next, "-m", "Merge "+next)
		if err != nil {
			return nil, err
		}
		commit = strings.TrimSpace(string(merged))
	}
	return r.files(tree)
}

// keep is the tree that is tree with each of paths as the commit commit
// holds it, or without it when commit holds none: a conflicted file, whose
// markers git wrote into tree, kept as the side already merged has it. The
// entries come from one ls-tree, whose lines update-index reads as they are;
// an entry with the mode 0, written first for each path, removes it, which
// --force-remove would were the clone not bare.
func (r *Repo) keep(tree, commit string, paths []string) (string, error) {
	listed, err := r.git(append([]string{"ls-tree", commit, "--"}, paths...)...)
	if err != nil {
		return "", err
	}
	var info strings.Builder
	for _, path := range paths {
		info.WriteString("0 " + strings.Repeat("0", len(tree)) + "\t" + path + "\n")
	}
	if listed != "" {
		info.WriteString(listed + "\n")
	}
	dir, err := os.MkdirTemp("", "itos-template-index-")
	if err != nil {
		return "", err
	}
	defer func() { _ = os.RemoveAll(dir) }()
	env := []string{"GIT_INDEX_FILE=" + filepath.Join(dir, "index")}
	if _, err := (command{dir: r.dir, env: env}).output("read-tree", tree); err != nil {
		return "", err
	}
	if _, err := (command{dir: r.dir, env: env, stdin: strings.NewReader(info.String())}).output("update-index", "--index-info"); err != nil {
		return "", err
	}
	written, err := command{dir: r.dir, env: env}.output("write-tree")
	return strings.TrimSpace(string(written)), err
}

// Tags are the clone's tags that name a commit, read by one git
// for-each-ref: a lightweight tag's commit, or the commit an annotated tag
// names. A tag naming a tree, a blob or another tag names no commit here.
func (r *Repo) Tags() ([]port.Tag, error) {
	out, err := r.git("for-each-ref", "--format=%(refname:strip=2)%00%(objecttype)%00%(objectname)%00%(*objecttype)%00%(*objectname)", "refs/tags/")
	if err != nil {
		return nil, err
	}
	var tags []port.Tag
	for _, line := range strings.Split(out, "\n") {
		f := strings.Split(line, "\x00")
		switch {
		case len(f) != 5:
			continue
		case f[1] == "commit":
			tags = append(tags, port.Tag{Name: f[0], Commit: f[2]})
		case f[3] == "commit":
			tags = append(tags, port.Tag{Name: f[0], Commit: f[4]})
		}
	}
	return tags, nil
}

// IsAncestor is whether commit is of or one of its ancestors, as git
// merge-base --is-ancestor says: exit 0 it is, 1 it is not.
func (r *Repo) IsAncestor(commit, of string) (bool, error) {
	_, err := r.git("merge-base", "--is-ancestor", commit, of)
	if exitCode(err) == 1 {
		return false, nil
	}
	return err == nil, err
}

// History is the commits of head and not of without, read by one git log.
// Each record is \x01, the message, \x02 and, ended by NUL with -z, the
// paths, a newline before the first. A merge's paths are those of git's
// combined diff, the files it holds as no parent does, so what a merged
// branch brought is counted on its own commits alone.
func (r *Repo) History(head string, without []string) ([]port.Commit, error) {
	args := []string{"log", "-z", "--no-show-signature", "--root", "--no-renames", "--diff-merges=dense-combined", "--name-only", "--format=%x01%B%x02", head}
	for _, c := range without {
		args = append(args, "^"+c)
	}
	out, err := run(r.dir, append(args, "--")...)
	if err != nil {
		return nil, err
	}
	var commits []port.Commit
	for _, record := range strings.Split(string(out), "\x01")[1:] {
		message, rest, _ := strings.Cut(record, "\x02")
		c := port.Commit{Message: message}
		for _, path := range strings.Split(rest, "\x00") {
			if path = strings.TrimPrefix(path, "\n"); path != "" {
				c.Paths = append(c.Paths, path)
			}
		}
		commits = append(commits, c)
	}
	return commits, nil
}

// files are every file of tree, in git's order, each with its contents but
// a submodule's, which the clone does not hold.
func (r *Repo) files(tree string) ([]port.File, error) {
	out, err := run(r.dir, "ls-tree", "-r", "-z", "--full-tree", tree)
	if err != nil {
		return nil, err
	}
	var files []port.File
	var oids []string
	var blobs []int // the index in files of each of oids
	for _, record := range strings.Split(string(out), "\x00") {
		if record == "" {
			continue
		}
		meta, path, ok := strings.Cut(record, "\t")
		fields := strings.Fields(meta)
		if !ok || len(fields) != 3 {
			return nil, fmt.Errorf("reading the template's files: git ls-tree wrote %q", record)
		}
		f := port.File{Path: path, Mode: mode(fields[0])}
		if f.Mode != fs.ModeIrregular {
			oids = append(oids, fields[2])
			blobs = append(blobs, len(files))
		}
		files = append(files, f)
	}
	err = r.blobs(oids, func(i int, data []byte) error {
		files[blobs[i]].Data = data
		return nil
	})
	return files, err
}

// mode is the port's mode of a tree entry's, as git records it: 100755 an
// executable file, 120000 a symbolic link, 160000 a submodule's commit, any
// other a file.
func mode(git string) fs.FileMode {
	switch git {
	case "100755":
		return 0o755
	case "120000":
		return fs.ModeSymlink | 0o777
	case "160000":
		return fs.ModeIrregular
	default:
		return 0o644
	}
}

// blobs calls each with the contents of each object of oids, in order, read
// by one git cat-file.
func (r *Repo) blobs(oids []string, each func(i int, data []byte) error) error {
	if len(oids) == 0 {
		return nil
	}
	pr, pw := io.Pipe()
	done := make(chan error, 1)
	go func() {
		c := command{dir: r.dir, stdin: strings.NewReader(strings.Join(oids, "\n") + "\n")}
		err := c.stream(pw, "cat-file", "--batch")
		_ = pw.CloseWithError(err)
		done <- err
	}()
	br := bufio.NewReader(pr)
	var readErr error
	for i := range oids {
		if readErr = readBlob(br, oids[i], func(data []byte) error { return each(i, data) }); readErr != nil {
			break
		}
	}
	_ = pr.CloseWithError(errors.New("read"))
	if err := <-done; err != nil && readErr == nil {
		return err
	}
	return readErr
}

func readBlob(r *bufio.Reader, oid string, each func([]byte) error) error {
	header, err := r.ReadString('\n')
	if err != nil {
		return fmt.Errorf("reading the object %s: %w", oid, err)
	}
	fields := strings.Fields(header)
	if len(fields) != 3 || fields[1] != "blob" {
		return fmt.Errorf("reading the object %s: git cat-file wrote %q", oid, strings.TrimSpace(header))
	}
	size, err := strconv.Atoi(fields[2])
	if err != nil {
		return fmt.Errorf("reading the object %s: %w", oid, err)
	}
	data := make([]byte, size+1)
	if _, err := io.ReadFull(r, data); err != nil {
		return fmt.Errorf("reading the object %s: %w", oid, err)
	}
	return each(data[:size])
}
