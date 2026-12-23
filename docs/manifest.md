# The manifest

A template says what it offers in one file, `itos-template.yaml`, at the top of its root branch and
merged down into every stack and feature branch with the rest of the root (decision 8), so each
branch carries the same manifest and stays a real project. `itos-template new` reads it from the
template's default branch, which is its root branch, and so does `itos-template check`. The manifest
is never part of a render.

## An example

The fixture the scenarios render (`features/testdata/acme/main/itos-template.yaml`):

```yaml
version: 2
# The root's checks, run in every render first, then the stack's, then the
# features' (features/check.feature's description).
checks:
  - [git, ls-files, --error-unmatch, README.md]
stacks:
  - name: go
    checks:
      - [git, ls-files, --error-unmatch, cmd/acme-widget/main.go]
  - name: python
    checks:
      - [git, ls-files, --error-unmatch, pyproject.toml]
features:
  - name: cli
    stack: go
    checks:
      - [git, ls-files, --error-unmatch, cli.txt]
  - name: web
    stack: go
    needs: [cli]
  - name: cli
    stack: python
questions:
  - name: name
    literal: acme-widget
    question: What is the project's name?
    pattern: "[a-z][a-z0-9]*(-[a-z0-9]+)*"
    case_forms: true
  - name: module
    literal: example.com/acme/widget
    question: What is the project's module path?
    pattern: "[a-z0-9.-]+(/[a-z0-9._-]+)+"
    default: example.com/you/project
template_only:
  - .github/workflows/template.yml
```

## The keys

| Key             | What it holds                                                                                           |
| --------------- | ------------------------------------------------------------------------------------------------------- |
| `version`       | `6`, this page's format; each earlier version lacks the keys a later one adds. Required.                |
| `stacks`        | The stacks, at least one, each a `name` and its `checks`, `setup` and `generated`, if any.              |
| `features`      | The features: each a `name`, its `stack`, the features it `needs` and its `checks`, `setup` and `generated`, if any. |
| `questions`     | The literals the answers replace, and the questions asked for them.                                     |
| `template_only` | Paths only the template keeps, left out of every render.                                                |
| `checks`        | The root's checks, run in every render first. Version 2.                                                |
| `unsupported`   | The combinations the template cannot support, each its `stack` and `features`. Version 2.               |
| `first_commit`  | The made project's first commit message, a string. Version 4. Optional.                                 |
| `setup`         | The root's setup steps, printed first for the person to run once a project is made. Version 5.          |
| `generated`     | The root's generated files, each a `path` and the `run` command that writes it. Version 6.              |

The manifest is JSON data written as YAML, and read strictly (`docs/CONFIG.md`, rule 1): a tool
may write JSON into `itos-template.yaml` and it reads the same, while what JSON cannot say is
refused, every problem named with its line. That is a tag (`!foo`, or a core one written out, as
`!!str`), an anchor, an alias, a merge key (`<<`), a second document after a `---`, a key that is
not a string and a key given twice. The non-specific tag `!` is the one tag taken, read as if it
were not there: it marks a plain value as no other tag's, building no object and expanding nothing,
and the reader takes what is only spelling, as quotes, comments and flow style are.

A key the format does not list is refused, so a misspelt key never passes for an option. Version 2
adds `checks` (on the top, on a stack and on a feature) and `unsupported`; a manifest of version 1
is read as it always was, a template with no checks, and refuses those keys, so a manifest written
for version 2 is never misread as one without them. Version 3 adds a check's long form, which says
what the check scans a render for ([Checks](#checks)); version 2 refuses it. Version 4 adds
`first_commit`, the message of a made project's first commit ([The first
commit](#the-first-commit)); version 3 refuses it. Version 5 adds `setup` (on the top, on a stack and
on a feature), the steps `new` prints for the person to run ([Setup steps](#setup-steps)); version
4 refuses it, an empty list too. Version 6 adds `generated` (on the top, on a stack and on a
feature), the files a command writes again once a render is written ([Generated
files](#generated-files)); version 5 refuses it, an empty list too.

### Branches

The manifest names no branch; the names follow from the stacks and features:

- The **root** is the template's default branch (`main`, say): what every stack shares.
- A **stack** `go` is the branch `stack/go`, branched off the root.
- A **feature** `cli` of the stack `go` is the branch `go/cli`, branched off its stack, or off the
  feature it needs (`go/web` off `go/cli`).

A stack or feature name is lowercase letters, digits, dots, dashes and underscores. Two stacks may
have features of the same name (`go/cli`, `python/cli`): on the command line, `--feature cli`
means the chosen stack's, and `--feature python/cli` names one by its branch.

`new` renders the stack's branch merged with the chosen features' branches by git, in the order the
manifest lists the features, so the order of the command line never changes a render. A feature
of another stack, or a feature whose `needs` are not all chosen, is refused: a needed feature is
never added unasked. A merge that leaves conflicts is a defect of the template, refused naming
the branches; merge them in the template and resolve it there.

### Combinations

A combination is a stack and the features merged onto it, written as `check` reports it: the stack,
then each feature's name in the manifest's order, joined by ` + ` (`go + cli + web`). The
combinations a manifest allows are derived, never listed: each stack alone, and each stack with
every set of its features in which every feature's needs are in the set too. The fixture allows
`go`, `go + cli`, `go + cli + web`, `python` and `python + cli`.

Each feature that needs no other doubles its stack's combinations (3 make 8 renders, 10 make
1,024), and `check` renders and checks every one, so a template keeps its features few and lists
under `unsupported` what it cannot support:

```yaml
unsupported:
  - stack: go
    features: [cli, web]
```

An entry is a stack and exactly the features it lists, by their names in the stack, in any order;
`features` left out is the stack alone. `check` neither renders nor checks it, and `new` refuses
it with exit 1, naming it. An entry naming no combination the manifest allows (a stack or a feature
it does not list, a feature named twice, a feature without the features it needs) is a manifest
refused.

### Checks

A check is a command, written as a list of words, the program first:

```yaml
checks:
  - [go, build, ./...]
  - [go, test, ./...]
```

It runs with no shell, so it means the same on Linux, macOS and Windows: no quoting, no pipes, no
variables, no globs. A template that wants a shell writes `[sh, -c, "…"]` itself, and runs where
that shell is. A check written as one string is refused.

Checks live beside what they check: `checks` on the manifest's top for the root, and `checks` on
each stack and each feature. A combination's checks are the root's, then its stack's, then its
features' in the order the manifest lists the features. Each runs in the render's top folder, its
standard input empty, in itos-template's environment (less the variables that point git at another
repository), and each word has the literals replaced by the answers as a text file's contents
have, so `[go, run, ./cmd/acme-widget]` runs `./cmd/blue-fox` in a render whose name is
`blue-fox`. A check passes when it exits 0. A combination's checks stop at its first failure, as
a CI job's steps do; the checks after it are reported skipped.

From version 3 a check may be written in its long form, `{run: [words…], scans: [what it scans]}`,
which runs `run` as the list of words runs, and says what the check scans each render for. The list
of words stays a check in every version. `scans` takes one value for now, `credentials`: the check
scans the render for leaked credentials (decision 21). Any other value is refused.

```yaml
version: 3
checks:
  - [go, test, ./...]
  - {run: [gitleaks, dir, ., --redact], scans: [credentials]}
```

itos-template scans no render for credentials itself, and knows no tool that does: a template marks
its own check, and `check` warns when no check of the template is marked. One way is
[gitleaks](https://github.com/gitleaks/gitleaks), pinned to a version and checksum as a template
pins its other tools, run as the root's check so every render is scanned.

### Questions

| Key          | What it holds                                                                          |
| ------------ | -------------------------------------------------------------------------------------- |
| `name`       | The answer's name on the command line (`--answer name=blue-fox`) and in the record.     |
| `literal`    | The value the template uses where the answer goes.                                      |
| `question`   | The question asked on a terminal.                                                       |
| `pattern`    | A Go regular expression (RE2) the whole answer must match. Optional.                    |
| `default`    | The answer taken with `--defaults`, or by an empty line on a terminal. Optional.        |
| `case_forms` | `true` to replace the literal in its five case forms; `false` (the default) as written. |

An answer is never empty, and is free text as PRECIS (RFC 8264) takes it, its FreeformClass,
whatever the pattern: it holds no control character and none that prints as nothing or moves the
text around it, a right-to-left override, a zero-width space, a Hangul filler or a variation
selector among them, so an emoji written with U+FE0F is refused. The zero-width non-joiner and
joiner, U+200C and U+200D, are taken only where a script spells with them, after a virama or
between letters that join, as Persian and Hindi write; between Latin letters, or the people of a
family emoji, they are refused. A refusal names the character by its code point, and an answer
taken is used as given, never normalized. A `default` must be an answer its question takes, and is
held to this when the manifest is read.

**Case forms.** With `case_forms: true` the literal is written in kebab case, lowercase words of
letters and digits joined by dashes, two words or more, and its five forms must be five different
strings. The answer is written the same way. Each form of the literal is replaced by the same form
of the answer:

| Form        | Literal       | Answer `blue-fox` |
| ----------- | ------------- | ----------------- |
| kebab       | `acme-widget` | `blue-fox`        |
| snake       | `acme_widget` | `blue_fox`        |
| camel       | `acmeWidget`  | `blueFox`         |
| Pascal      | `AcmeWidget`  | `BlueFox`         |
| upper snake | `ACME_WIDGET` | `BLUE_FOX`        |

The dashes are the only word breaks: nothing is guessed, so `http-server` is `HttpServer`, never
`HTTPServer`, and a render is the same whatever version of itos-template makes it.

Two forms are one string when the first word starts with a digit: `2fa-code` is `2faCode` in both
camel and Pascal case. When every word is digits alone, snake and upper snake are one too: `1-2` is
`1_2` in both. One string cannot be replaced by two answers, so the manifest refuses such a
literal, naming the forms that collide; start its first word with a letter (`code-2fa`,
`v1-2`). An answer is not held to this: the answer `2fa-code` only renders the literal's camel and
Pascal forms alike.

**Where literals are replaced.** In every text file's contents (a file with no NUL byte in its
first 8000 bytes, as git tells text from binary; any other file is copied as it is), in each
element of every file and folder name, and in a symbolic link's target. Replacement works within
lines: a line ending is never touched, so a file with CRLF keeps it. Where two literals match at
one place, the longer is replaced. Two literals, or two forms, may not be the same string, and the
answers may not make two files one name, a file the folder of another, or a name no file can have
(`..`, a `/` within it). A render refuses such answers before writing anything, naming every
clash, in the order of the names the answers make.

### The first commit

`new` commits the render as the made project's first commit. Without `first_commit` its message
is itos-template's own:

```text
chore: make the project from its template

Made by itos-template new from ../acme: the stack go, the features cli. .itos-template.yaml records the render.
```

A template that holds its projects to commit rules (itos, or any commit lint) judges that commit
too: on the made project's first push its CI has no green run to start from, so it judges the
whole history, and a rule the message breaks (a chore needing a `Task:` footer, say) fails it.
The template knows its own rules, so from version 4 its manifest gives the message, and the first
commit passes them. A template held to itos makes it a chore with a `Task:` footer, as its rules
ask of a chore, naming a task its ledger ships as done, the project's start (`T-1` here): the task
is in the made project's ledger, as the footer needs, and done, it leaves the project nothing to
finish:

```yaml
version: 4
first_commit: |
  chore: start acme-widget

  Made from the acme template by itos-template new; .itos-template.yaml
  records the render.

  Task: T-1
```

`first_commit` is the whole message, a string: its first line the header, then, if any, a blank
line, a body and footers, as `git commit` takes them. A block scalar (`|`) keeps its lines as
they are written. The literals in it are replaced by the answers as a text file's contents are,
case forms included, within lines (the message above makes `chore: start blue-fox`). A message
whose first line is empty or blank is refused, naming `first_commit`: git would drop that line and
take the next for the header, a footer as likely as not. So is one holding a NUL, which no commit
message can. git commits the message as it commits any given with `-m`: lines' trailing
whitespace and the blank lines at its ends removed, runs of blank lines made one, and every other
line kept, one starting with `#` too, whatever the person's `commit.cleanup` says.

`check` renders each combination through the same code, so each render's first commit carries the
message too.

### Setup steps

What a made project needs set up before it is worked in (its hooks, its tools) is the template's to
say, never the generator's (decision 7): from version 5, `setup` lists steps on the top for the
root, on each stack and on each feature, each step a list of words, the program first, as a check
is, and never one string:

```yaml
version: 5
setup:
  - [itos, init, --agent-rules]
stacks:
  - name: go
    setup:
      - [git, config, core.hooksPath, tools/hooks]
      - [sh, -c, "go mod download && go build ./cmd/acme-widget"]
```

`new` runs none of them. It prints the steps of the combination it made, after what it made, for
the person to read and run in the made project's folder: a line heading them, then one step to a
line, in the order checks run (the root's, then the stack's, then the features' in the manifest's
order). Each word has the literals replaced by the answers as a check's words have, so the step
above prints `./cmd/blue-fox` in a project named `blue-fox`.

```text
Made made from ../acme: the stack go, no features.
itos-template ran none of the template's setup steps; run them in made:
itos init --agent-rules
git config core.hooksPath tools/hooks
sh -c 'go mod download && go build ./cmd/blue-fox'
```

A step line is only the words a shell should run, each quoted for a POSIX shell (sh, bash, zsh)
and joined by one space: a word of only ASCII letters, digits and `@%+=:,./_-` as it is, an empty
one as `''`, and any other in single quotes, each `'` in it written `'"'"'`. Pasted into a shell,
the step runs its own words, not the shell's reading of them. cmd.exe and PowerShell quote
otherwise: a template meaning to set up on Windows writes words that need no quoting. With `--json`
the heading and the steps go to the error output, so the object stays alone on standard output. A
template that lists no step prints nothing about setup.

A step is the template's code, shown to a person who has not yet chosen to trust it, and quoting
cannot make a control character safe to print: an escape sequence in a word can make a terminal
show another step than the one pasted. So a word holding a control character (tab, CR and LF
included) is a manifest refused, exit 2, each named with its line, before anything is written.
A word holding a character Unicode lists as Default_Ignorable_Code_Point, or a line or paragraph
separator (U+2028, U+2029), is refused the same way, named by its code point: it prints as nothing
or moves the text around it, so the step read is not the step run. The set is Unicode's, from Go's
tables: every format character (Cf: a right-to-left override, a zero-width space or joiner), the
Hangul fillers (U+115F, U+1160, U+3164, U+FFA0), the combining grapheme joiner U+034F and the
variation selectors among them. An emoji written with a variation selector (U+FE0F after a heart)
or with joiners (U+200D between the people of a family) is refused with them: write it without
the selector, which most terminals draw the same.

### Generated files

A file a tool writes, a lockfile above all, cannot be merged: two sibling features that each add a
dependency each carry the lockfile their branch's install wrote, git's merge of the two conflicts in
it, and no branch of the template can resolve that, since the siblings share none. From version 6,
`generated` lists such files on the top, on each stack and on each feature: each a `path` in the
render, written as a `template_only` path is, and the `run` command that writes it, a list of words,
the program first, as a check is, run with no shell:

```yaml
version: 6
stacks:
  - name: ts
    generated:
      - path: pnpm-lock.yaml
        run: [pnpm, install, --lockfile-only]
features:
  - name: react
    stack: ts
  - name: workers
    stack: ts
```

A file every feature of a stack changes is listed once, on the stack, never on each feature.

A combination's entries are the root's, then its stack's, then its features', in the manifest's
order. While the chosen branches merge, a conflict confined to the paths those entries list keeps
the side already merged; a conflict in any other path is still a defect of the template, refused
with exit 1 as before. Once the render is written, each entry's command runs in the render's top
folder, in that order, on every render that lists it, a merge with no conflict included, and what
it wrote is part of the made project's first commit. `check` runs them the same way, in each
combination's temporary folder, before the combination's checks: each is shown in the report as a
check is, and one that fails fails its combination, its checks not run. Each word has the literals
replaced by the answers, as a check's words have.

A command is the template's code and may need the network: `pnpm` asks its registry, so a render
that lists one is not offline. `new` prints each command as it runs it, on standard output, or on
the error output with `--json`, as it prints setup steps, so nothing of the template's runs
unseen. A command that cannot start or exits other than 0 refuses the render with exit 1, naming
the file and the command, and leaves no folder behind.

`update` keeps the project's side of each file the target release's manifest lists for the
project's combination, whatever the release and the project changed what it is written from: it
merges every other path as it does, then runs each command in the project's top folder, in a
render's order, printing it as `new` does, and stages what it wrote with the merge. It still
commits nothing. A command that fails refuses the update with exit 1, naming the file and the
command, the rest of the merge staged and the file as the project had it, for the person to run
the command and stage its file. While the merge has conflicts in other paths no command runs, as
the files it reads are not yet the ones the person means: resolve them, then run the command.

A path may meet only one entry in a combination: one the root lists is listed nowhere else, one a
stack lists is listed on none of its features, and two features of a stack list different paths.
Two stacks may each list the same path, each with its own command. A manifest that lists one twice
in a combination is refused, exit 2, naming the path.

A manifest has no way to leave one combination out of the generated files, and needs none: an
entry on a feature applies whenever that feature is chosen, and a combination a template cannot
support is listed under `unsupported`.

### Paths only the template keeps

Each `template_only` entry is a path relative to the template's top, written with `/`: a file, or
a folder and everything under it. The template's own CI, the one that renders every combination,
is the usual one. The manifest itself is always left out.

## What check reports

`itos-template check [<template>]` renders every combination the manifest allows, each as `new`
renders it, in a temporary folder of its own, scans it for leftover literals, runs its checks there
and removes the folder. The
template is anything git clone takes, the repository `check` runs in when none is named. `check` never
asks: every answer comes from `--answer`, or with `--defaults` from its question's default, and a
missing one is refused, exit 2, each named, before anything is rendered. Each render's first commit
is made as `itos-template check`, so a CI that sets no git identity can run it, with the message
`new` gives it ([The first commit](#the-first-commit)).

A **leftover** is a literal a render kept in a form no answer replaced: a case-forms literal's words,
in order and in any case, joined by nothing, a space, `.`, `-`, `_` or `/` (`Acme Widget` in a
heading, `acmewidget` in a host name), or a literal without case forms as it is written, found in a
text file's contents, a link's target or a path. A binary file is not read, as no answer replaces
anything in it. Each leftover fails its combination: write that spot in one of the five forms, so
the answer replaces it, or name it otherwise. The combination's checks still run.

Its report, on standard output, is a block per combination, in the order of
[Combinations](#combinations), then an empty line and a count:

```text
go: failed
  leftover: "acme.widget" in the path docs/acme.widget.md
  leftover: "Acme Widget" at docs/title.md:1
  passed: git ls-files --error-unmatch README.md
  passed: git ls-files --error-unmatch cmd/blue-fox/main.go
go + cli + web: failed
  passed: git ls-files --error-unmatch README.md
  passed: git ls-files --error-unmatch cmd/blue-fox/main.go
  passed: git ls-files --error-unmatch cli.txt
  failed: git ls-files --error-unmatch missing.txt
    | error: pathspec 'missing.txt' did not match any file(s) known to git
    | Did you forget to 'git add'?
  skipped: go test ./...
python + cli: failed
  not rendered
    | merging the template's branch python/cli into stack/python leaves conflicts in pyproject.toml: …

1 of 3 combinations passed.
```

- A combination's line is its name, a colon and `passed` or `failed`, at the start of the line.
- Each leftover follows, indented two spaces: `leftover:`, the text found in double quotes as Go
  writes a string, then where: ` at ` and the path, a colon and the line (from 1), for one in a
  file, or ` in the path ` and the path, for one in a path. The path is written as a check's word
  is. A render's leftovers come in the order of its files, a file's path before its lines.
- Each check follows, indented two spaces: `passed:`, `failed:` or `skipped:` and the check as it
  ran, the answers in place. A word is written as it is, unless it is empty or holds a space, a
  quote, a backslash or a character that does not print: then it is in double quotes, as Go writes
  a string.
- A failed check is followed by what it wrote, its standard output and error as they came, each
  line indented four spaces after a `|` (a space between them when the line is not empty). A
  program that cannot be started fails, and its output says why.
- A render that failed is `not rendered`, indented two spaces, followed by why in the same way.
- The last line is `<passed> of <all> combinations passed.`

`check` exits 0 when every combination rendered, kept no literal and passed every check, 1 when
any render, scan or check failed, 2 for a missing answer or a manifest refused, and 3 when git cannot
reach the template.

When no check of the template is marked `scans: [credentials]`, `check` warns on its error output,
before its report, and the warning changes no exit code:

```text
itos-template: warning: no check of the template is marked as scanning its renders for credentials: mark the one that does with scans: [credentials], in a check's long form (docs/manifest.md)
```

### Checking a template in its CI

`check` renders the template's branch heads, what `itos-template release` will tag, never its
working tree; with `--ref` it renders that release instead, as `new` does (see "Releases" below),
and the release is read from the tags the repository holds. With no template
named, it reads the repository it runs in, from its top whatever folder of it it runs in, and takes
each branch the manifest names from the local branch of that name, else from origin's
remote-tracking branch of that name. A checkout as git clone or actions/checkout leaves one, its
other branches only origin's, is checked as it is, with no fetch first.

The root branch, where the manifest is read, is the branch `HEAD` names. A detached `HEAD`, as
actions/checkout leaves on a pull request, names none: the root is then the branch origin's `HEAD`
names, as git clone records it, else as origin says it (`git ls-remote`). On a pull request, `check`
so renders the branches as they are, not the change the pull request proposes.

actions/checkout fetches only the commit it checks out unless told to fetch the whole history, which
every branch's remote-tracking branch needs, and the tags `check --ref` reads. With GitHub Actions:

```yaml
- uses: actions/checkout@v5
  with:
    fetch-depth: 0
- run: itos-template check --answer name=blue-fox --defaults
```

## What comes later

The format grows with the items that need it, each with the version that names its keys, so a
template written for a later itos-template is refused by an earlier one rather than misread:

- nothing yet: running the setup steps for the person, under a flag naming what it risks (the idea
  new-trust), needs no key of its own.

## Releases

A template release (decision 36) is one version tagged `<branch>/<version>` on every branch the
manifest lists, the root included: `main/v1.2.0`, `stack/go/v1.2.0`, `go/cli/v1.2.0`. They are plain
git tags, so any clone fetches them; a template's tag is never a bare `v1.2.0`, which is how a
project tags its own releases. The version is the tag's last path segment, since a branch's name
holds slashes, and a version semver refuses (golang.org/x/mod/semver: `latest`, `1.2.0`) is no
release's. A release's manifest is the one its root's tag holds, and the branches it lists are the
ones the release must tag.

A release is complete when every branch its manifest lists carries its tag at a commit on that
branch: the branch's head or one of its ancestors. A tag moved off its branch, or left on a branch
deleted since, is a tag the release lacks.

- `new` renders the newest release: the highest version by semver with no pre-release part
  (`v1.2.0`, not `v1.3.0-rc.1`) whose release is complete, an incomplete one skipped. It is never
  the one tagged last, so a backport cut after a newer release never wins.
- `new --ref v1.3.0-rc.1` renders the release it names, a pre-release too. A version no branch
  carries a tag of is a usage error, exit 2, naming it and the versions the root's tags name; a
  release a branch lacks its tag of is refused with exit 1, naming each such branch. Both are
  refused before anything is written.
- A template with no complete release renders its branch heads, and `new` says so once on its error
  output, with `--json` too, so the object stays alone on stdout:

  ```text
  itos-template: the template /home/you/acme has no release, one version tagged <branch>/<version> on every branch its manifest lists: new rendered its branch heads, and the record names no release
  ```

- `check` proves the branch heads by default, what `itos-template release` will tag, and says
  nothing of releases; `check --ref` proves a release, refused as `new` refuses it.
- `itos-template release v1.2.0`, run in the template's repository, cuts one
  (`features/release.feature`, q-50 to q-53). It runs `check`'s own work over the heads `check`
  reads, each listed branch's local head, else origin's, and only once every combination passes tags
  exactly those commits, each tag annotated, its message naming the version. It needs an origin, and
  refuses, naming it, a listed branch whose local head is ahead of, behind or diverged from
  origin's, or not on origin, before `check` runs. The version is `vX.Y.Z` with an optional
  pre-release, else a usage error, exit 2; one any listed branch carries a tag of already, a partial
  release's included, is refused with exit 1, naming the tag. A backport and a pre-release are cut,
  and neither becomes the release `new` renders by default. Nothing is pushed: `release` prints the
  one command that publishes the tags, `git push --atomic origin` and each tag, for the person to
  run; a tag git refuses midway takes back the tags made before it.
- `itos-template release`, with no version, works one out for all the branches, so a workflow can
  release after its checks pass. Each branch's commits are counted since its tag of the newest stable
  complete release, or its whole history with none, from `v0.0.0`. A `feat` bumps the minor; a
  breaking change (`!`, or a `BREAKING CHANGE:` footer) the major, or before v1 the minor; any other
  commit that changes a file a render carries, the patch. A commit changing only `template_only`
  paths and the manifest calls for nothing. The largest bump wins. It names the branch and commit
  that decided, and with nothing to release says so, exits 0, and runs no check. It needs the whole
  history and the tags (`fetch-depth: 0` with actions/checkout). Nothing is pushed, as above.

## The record a made project keeps

`new` writes `.itos-template.yaml` at the made project's top and commits it with the render
(decision 10): the template, the release rendered, the stack, the features, the answers, and the
commit each of the template's branches was at, the root included: a release's tagged commits, or
the heads'. A template may not hold a file of that name.

`adopt` writes the same record beside an existing project, for the release `--ref` names and the
stack, features and answers given (decision 24, `features/adopt.feature`): it renders that release
as `new` does, writes nothing else, and leaves the record unstaged and uncommitted, for the person
to commit through the project's own gates before `update`. With `--merge` it merges that render into
the project with git's own merge over an empty base, as `update` merges, and leaves the record
staged with the merge, uncommitted.

`update` reads the record at the project's HEAD (`features/update.feature`): it renders again the
render the record names, from its branch commits, never from a tag, and the target release with the
record's stack, features and answers, merges the difference into the project with git's own merge
(decision 38), and leaves the new record staged with the merge, uncommitted (decision 37). It reads
the record as strictly as the manifest (decision 22): an unknown key, or a version other than 1, is
refused, and so is a declined path written as no path in the project is, or listed twice.

`declined` lists the paths the project turns down (GitHub issue #3), in the order given, each once,
and is left out when it declines none. Each is written as a `template_only` path is, and judged by
the same rule: relative to the project's top, with `/`, a file or a folder covering everything under
it, never a glob. `adopt --decline` lists them, beside `--merge`, which leaves them out of the merge,
or `--force`, which writes the record alone; a path a later release adds is declined by adding it to
the list by hand and committing the record. `update` leaves each out of the old render and the new
alike, so no release changes, adds or removes it, the project's own file there, or its absence,
stays, and the new record keeps the list.

`declined` joined the record's version 1, unbumped. The reader refuses a key it does not know
(decision 22), so an older itos-template refuses a record that declines paths, exit 2, naming the
key, rather than misreading it as one declining none and bringing those paths back; a record
declining none has no such key and reads the same in every version. A bump would refuse every
record this itos-template writes, declining or not, and give an older one nothing the refusal of
the key does not already give it.

`release` names the version of the release rendered (decision 36), beside the branch commits, which
stay what reproduces the render; a render of the branch heads has no `release` key. The key joined
the record's version 1, unbumped: no itos-template before it reads a record at all (update and
adopt come after it), so none can misread one, and an older itos-template's `new` writes a record
without the key, as a render of its heads.

The template is recorded by a name `update` can reach again from anywhere on the machine, holding
no credential, though `new` clones it by the name as given (record-name):

- A URL's userinfo is left out: `https://x-access-token:<token>@host/acme.git` is recorded as
  `https://host/acme.git`, as bug-4 leaves it out of every error. The record is committed, so a
  credential there would sit in the made project's history; `update` reaches the template through
  git's credential helper instead (decision 9, `git help credentials`), and `new` says so once on
  its error output. The same name is the one `new` prints, puts in `--json`'s `template` and in the
  first commit's message.
- A relative path (`../acme`) is recorded as the absolute path it named from the folder `new` ran
  in, written as the system writes a path: `/home/you/acme`, or `C:\Users\you\acme` on Windows,
  whichever separators it was given with. Recorded as given it would reach the template only from
  that folder. A made project published elsewhere then carries that machine's path, which names a
  folder, never a secret.
- An absolute path, a URL with no userinfo and an scp-like name (`git@host:path`, a user and no
  secret) are recorded as given. Each kind is told as git tells it, so the name recorded is the
  template git cloned; on Windows a path starting with a drive (`C:\acme`, `C:acme`) or a share
  (`\\server\share`) is absolute.

`check` records each of its renders' template by the same name, in its record and its first commit
(check-record-name-slice), so a template's own credential scan finds no credential its URL held in
a render; a render is thrown away, so `check` says nothing of the credential left out. The
repository `check` runs in, when it names none, is recorded by its top's absolute path, whatever
folder of it `check` ran in, written as the system writes a path, as a relative one is above
(check-here): `.` would name the render itself, so a template's check reading the record, or
running `update` in a render, would reach nothing.

The clone `new` renders from is a bare repository in a temporary folder, its origin the name as
given, removed when `new` ends; the made project is a repository of its own, with no remote.

```yaml
version: 1
template: /home/you/acme
release: v1.2.0
stack: go
features:
  - cli
answers:
  module: example.com/blue/fox
  name: blue-fox
commits:
  go/cli: 3f1c…
  main: 9a2e…
  stack/go: 7b44…
declined:
  - docs/sample
  - README.md
```

