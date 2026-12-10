@phase-1
Feature: new makes a project from a template
  itos-template new <template> <folder> renders a project from a template that
  is itself a real project (decision 1): the stack's branch merged with the
  chosen features' branches by git (decision 2), then each literal the
  manifest lists replaced by its answer in every case form, in file contents
  and file names. The manifest is itos-template.yaml on the root branch,
  merged down into every branch (decision 8). The template is anything git
  clone takes (decision 9). The made project records its render in
  .itos-template.yaml (decision 10), and its first commit is the render
  (decision 12). Answers not given are asked on a terminal and refused without
  one unless --defaults (decision 11); the scenarios run with no terminal, so
  asking is held by unit tests.

  new renders the template's newest release, or the one --ref names, and a
  template with no release its branch heads (releases, decision 36: the
  comment above ID-NEW-58). The fixture "acme" has no release, so the
  scenarios before releases' render its heads.

  The fixture template "acme" is a git repository the steps build from
  testdata, its branches:
    main          itos-template.yaml; README.md naming the literal acme-widget
                  in its five forms (acme-widget, acme_widget, acmeWidget,
                  AcmeWidget, ACME_WIDGET); logo.bin, a binary file holding
                  the bytes acme-widget after a NUL; and
                  .github/workflows/template.yml, which the manifest lists as
                  the template's own
    stack/go      main, plus cmd/acme-widget/main.go and go.mod declaring the
                  module example.com/acme/widget
    go/cli        stack/go, plus cli.txt
    go/web        go/cli, plus web.txt (the feature web needs cli)
    stack/python  main, plus pyproject.toml
    python/cli    stack/python, plus py-cli.txt
  Its manifest's questions: name, the literal acme-widget, a lowercase word
  or words joined by dashes, no default, replaced in its five case forms; and
  module, the literal example.com/acme/widget, default
  example.com/you/project, replaced as written, with no case forms. A feature
  is named by its name within the stack (cli) or by its branch (python/cli).
  The manifest's format is documented in docs/manifest.md, written by this
  slice.

  A text file is one with no NUL byte in its first 8 KB, as git tells them;
  any other file is copied as it is. In a step {template} stands for the
  fixture's path, and a folder is relative to the scenario's scratch folder.

  @ID-NEW-01 @slice-1
  Scenario: new renders the stack into a new folder, the answers in every case form in contents
    Given the template "acme"
    When itos-template runs with "new {template} made --stack go --answer name=blue-fox --answer module=example.com/blue/fox"
    Then it exits with code 0
    And the file "made/README.md" contains "blue-fox", "blue_fox", "blueFox", "BlueFox" and "BLUE_FOX"
    And the file "made/go.mod" contains "module example.com/blue/fox"
    And no text file of the project in "made" contains "acme-widget", "acme_widget", "acmeWidget", "AcmeWidget", "ACME_WIDGET" or "example.com/acme/widget"

  @ID-NEW-02 @slice-1
  Scenario: new replaces a literal in file and folder names too
    Given the template "acme"
    When itos-template runs with "new {template} made --stack go --answer name=blue-fox --answer module=example.com/blue/fox"
    Then the file "made/cmd/blue-fox/main.go" exists
    And the path "made/cmd/acme-widget" does not exist

  # A binary file is left byte for byte: a replacement there could corrupt it.
  @ID-NEW-03 @slice-1
  Scenario: new leaves a binary file as the template has it
    Given the template "acme"
    When itos-template runs with "new {template} made --stack go --answer name=blue-fox --answer module=example.com/blue/fox"
    Then the file "made/logo.bin" is the same as the template's "logo.bin"

  @ID-NEW-04 @slice-1
  Scenario: new merges the chosen features onto the stack and leaves the others out
    Given the template "acme"
    When itos-template runs with "new {template} made --stack go --feature cli --answer name=blue-fox --answer module=example.com/blue/fox"
    Then it exits with code 0
    And the file "made/cli.txt" exists
    And the path "made/web.txt" does not exist
    And the path "made/pyproject.toml" does not exist

  @ID-NEW-05 @slice-1
  Scenario: new leaves the manifest and the template's own files out of the project
    Given the template "acme"
    When itos-template runs with "new {template} made --stack go --answer name=blue-fox --answer module=example.com/blue/fox"
    Then it exits with code 0
    And the path "made/itos-template.yaml" does not exist
    And the path "made/.github/workflows/template.yml" does not exist

  @ID-NEW-06 @slice-1
  Scenario: the made project is a git repository whose one commit holds the render
    Given the template "acme"
    When itos-template runs with "new {template} made --stack go --feature cli --answer name=blue-fox --answer module=example.com/blue/fox"
    Then the folder "made" is a git repository with exactly 1 commit
    And the working tree of "made" has no changes

  @ID-NEW-07 @slice-1
  Scenario: the record names the template, the stack, the features, the answers and the commit of each branch rendered
    Given the template "acme"
    When itos-template runs with "new {template} made --stack go --feature cli --answer name=blue-fox --answer module=example.com/blue/fox"
    Then the record in "made" names the template as "{template}"
    And the record in "made" names the stack "go" and the features "cli"
    And the record in "made" has the answer "name" as "blue-fox" and "module" as "example.com/blue/fox"
    And the record in "made" names the commit of the template's branches "main", "stack/go" and "go/cli"

  # record-name: the record keeps the template as it was named (decision 10), so update can reach
  # it again, and a name can hold what a made project must never keep. A URL with userinfo
  # (https://user:token@host/…) put the credential in the record, in the first commit's message,
  # in the line new prints and in --json's template field, all four in the made project's history
  # or its output; and a relative path (../acme) reached the template only from the folder new ran
  # in. bug-4 took the credential out of every error; this is the success side.
  #
  # The person's calls, 2026-10-09. A URL with userinfo is cloned as given, so a token in a URL
  # still works where a person or a CI job has nothing else, and is then kept out of all four: each
  # holds the URL with its userinfo cut by template.Redact, bug-4's rule. new says so once on its
  # error output, naming git's credential helper as how update will reach it (decision 9), over
  # refusing such a URL, which breaks a token-in-URL run, and over keeping it with a warning. A
  # relative path is recorded as the absolute path it named from the folder new ran in, so update
  # reaches it from anywhere on that machine, over recording it relative to the made project and
  # over keeping it as given; a made project published elsewhere then carries that machine's path,
  # which names a folder, never a secret. A URL or an scp-like name is recorded as given.
  #
  # The scenarios reach a URL with no network: git's url.<base>.insteadOf, set for the run only,
  # has git clone the fixture for a URL on example.invalid, which never resolves, while new sees and
  # records the URL as the person gave it. The credential is a fake one.
  @ID-NEW-55 @record-name
  Scenario: a template URL's credential reaches neither the made project nor what new prints
    Given the template "acme"
    When itos-template runs with git cloning the template for "https://x-access-token:ghp_EXAMPLETOKENNOTREAL@example.invalid/acme.git", with "new https://x-access-token:ghp_EXAMPLETOKENNOTREAL@example.invalid/acme.git made --stack go --answer name=blue-fox --defaults"
    Then it exits with code 0
    And the record in "made" names the template as "https://example.invalid/acme.git"
    And no file or commit of "made" holds "ghp_EXAMPLETOKENNOTREAL"
    And its standard output does not say "ghp_EXAMPLETOKENNOTREAL"
    And its error output does not say "ghp_EXAMPLETOKENNOTREAL"
    And its error output says "credential helper"

  @ID-NEW-56 @record-name
  Scenario: with --json the template new names holds no credential either
    Given the template "acme"
    When itos-template runs with git cloning the template for "https://x-access-token:ghp_EXAMPLETOKENNOTREAL@example.invalid/acme.git", with "new https://x-access-token:ghp_EXAMPLETOKENNOTREAL@example.invalid/acme.git made --stack go --answer name=blue-fox --defaults --json"
    Then it exits with code 0
    And its standard output does not say "ghp_EXAMPLETOKENNOTREAL"
    And its standard output says "https://example.invalid/acme.git"

  # {template-relative} is the fixture template's path relative to the folder itos-template runs
  # in, as a person types ../acme; the record must name the template by {template}, its absolute
  # path, whatever folder update later runs in.
  @ID-NEW-57 @record-name
  Scenario: a template named by a relative path is recorded by its absolute path
    Given the template "acme"
    When itos-template runs with "new {template-relative} made --stack go --answer name=blue-fox --defaults"
    Then it exits with code 0
    And the record in "made" names the template as "{template}"

  # releases: decision 9 has new render a template's newest release by default and --ref pick
  # one; decision 36 says what a release is. One version tagged <branch>/<version> on every
  # branch the manifest lists, the root included (main/v1.2.0, stack/go/v1.2.0, go/cli/v1.2.0),
  # so no template tag reads as a project's own vX.Y.Z. A release is complete when every listed
  # branch carries its tag. The newest is the highest stable semver that is complete: a
  # pre-release only when --ref names it, an incomplete release skipped by default and refused
  # when named. A template with no release renders its branch heads, as before releases existed
  # (decision 21), and says so on its error output. The record names the release beside the
  # branch commits, which stay what reproduces a render (decision 10); with no release it names
  # none. A --ref no release has is the person's mistake, exit 2, as adopt has it; an incomplete
  # release is the template's, exit 1, naming the branch without its tag.
  #
  # The fixture "acme released": acme, then three releases, v1.0.0, v1.1.0 and v1.2.0-rc.1, each
  # committing release.txt holding its version on main, merging main down into every branch and
  # tagging every branch <branch>/<version>; then every branch moved one commit past the last,
  # release.txt holding heads. A render's release.txt says which it came from.
  @ID-NEW-58 @releases
  Scenario: new renders the newest complete stable release by default and records it
    Given the template "acme" released as "v1.0.0", "v1.1.0" and "v1.2.0-rc.1"
    When itos-template runs with "new {template} made --stack go --feature cli --answer name=blue-fox --defaults"
    Then it exits with code 0
    And the file "made/release.txt" contains "v1.1.0"
    And the record in "made" names the release "v1.1.0"

  @ID-NEW-59 @releases
  Scenario Outline: new renders the release --ref names, a pre-release too
    Given the template "acme" released as "v1.0.0", "v1.1.0" and "v1.2.0-rc.1"
    When itos-template runs with "new {template} made --stack go --feature cli --answer name=blue-fox --defaults --ref <ref>"
    Then it exits with code 0
    And the file "made/release.txt" contains "<ref>"
    And the record in "made" names the release "<ref>"
    And its error output does not say "no release"

    Examples:
      | ref         |
      | v1.0.0      |
      | v1.2.0-rc.1 |

  @ID-NEW-60 @releases
  Scenario: new refuses a --ref no release has with exit 2, naming it, and writes nothing
    Given the template "acme" released as "v1.0.0", "v1.1.0" and "v1.2.0-rc.1"
    When itos-template runs with "new {template} made --stack go --answer name=blue-fox --defaults --ref v9.9.9"
    Then it exits with code 2
    And its error output says "v9.9.9"
    And the path "made" does not exist

  @ID-NEW-61 @releases
  Scenario: an incomplete release is skipped by default, the newest complete one rendered
    Given the template "acme" released as "v1.0.0", "v1.1.0" and "v1.2.0-rc.1", without the tag "go/cli/v1.1.0"
    When itos-template runs with "new {template} made --stack go --feature cli --answer name=blue-fox --defaults"
    Then it exits with code 0
    And the file "made/release.txt" contains "v1.0.0"
    And the record in "made" names the release "v1.0.0"

  @ID-NEW-62 @releases
  Scenario: new refuses an incomplete release --ref names with exit 1, naming the branch without its tag
    Given the template "acme" released as "v1.0.0", "v1.1.0" and "v1.2.0-rc.1", without the tag "go/cli/v1.1.0"
    When itos-template runs with "new {template} made --stack go --feature cli --answer name=blue-fox --defaults --ref v1.1.0"
    Then it exits with code 1
    And its error output says "go/cli"
    And its error output says "v1.1.0"
    And the path "made" does not exist

  @ID-NEW-63 @releases
  Scenario: a template with no release renders its branch heads, says so, and records no release
    Given the template "acme"
    When itos-template runs with "new {template} made --stack go --answer name=blue-fox --defaults"
    Then it exits with code 0
    And its error output says "no release"
    And the record in "made" names no release

  @ID-NEW-08 @slice-1
  Scenario: new takes a template by a git URL as by a path
    Given the template "acme"
    When itos-template runs with "new file://{template} made --stack go --answer name=blue-fox --answer module=example.com/blue/fox"
    Then it exits with code 0
    And the file "made/cmd/blue-fox/main.go" exists

  @ID-NEW-09 @slice-1
  Scenario: new writes into an existing empty folder
    Given the template "acme"
    And an empty folder "made"
    When itos-template runs with "new {template} made --stack go --answer name=blue-fox --answer module=example.com/blue/fox"
    Then it exits with code 0
    And the file "made/cmd/blue-fox/main.go" exists

  @ID-NEW-10 @slice-1
  Scenario: new refuses a folder that has files in it with exit 1, naming it, and leaves it as it was
    Given the template "acme"
    And a folder "made" holding the file "keep.txt"
    When itos-template runs with "new {template} made --stack go --answer name=blue-fox --answer module=example.com/blue/fox"
    Then it exits with code 1
    And its error output says "made"
    And the folder "made" holds only "keep.txt"

  # Without a terminal nothing can be asked: every missing answer is named at
  # once, so a script's author fixes them in one go.
  @ID-NEW-11 @slice-1
  Scenario: without a terminal new refuses missing answers with exit 2, naming every one, and writes nothing
    Given the template "acme"
    When itos-template runs with "new {template} made --stack go"
    Then it exits with code 2
    And its error output says "name"
    And its error output says "module"
    And the path "made" does not exist

  @ID-NEW-12 @slice-1
  Scenario: --defaults takes a missing answer's default
    Given the template "acme"
    When itos-template runs with "new {template} made --stack go --answer name=blue-fox --defaults"
    Then it exits with code 0
    And the file "made/go.mod" contains "module example.com/you/project"

  @ID-NEW-13 @slice-1
  Scenario: --defaults still refuses a missing answer that has no default with exit 2
    Given the template "acme"
    When itos-template runs with "new {template} made --stack go --defaults"
    Then it exits with code 2
    And its error output says "name"
    And the path "made" does not exist

  # answer-invisible: an answer lands in file contents, file names, the record and the setup
  # steps new prints, and a question with no pattern takes any answer. So an answer holding a
  # control character or one drawn as nothing (the set setup steps refuse: Cc, Zl, Zp and
  # Unicode's Default_Ignorable_Code_Point, setup-blank's) is refused wherever it comes from,
  # --answer, a terminal or the manifest's default, with exit 2 naming the question and the
  # character's code point, before anything is written. The answer is the person's own, so less
  # a threat than a template's step, yet a project name or a module path never wants one, and
  # the printed step or file can still mislead. The person's call, 2026-10-09: every answer,
  # always, over refusing it only where it would land in a step. Strict as steps are: an emoji
  # built with a selector ("My app" and a heart with U+FE0F) is refused too.
  #
  # Answers are judged by PRECIS (RFC 8264), its FreeformClass, through Go's
  # golang.org/x/text/secure/precis: the IETF's rules for which Unicode free text may hold. It
  # refuses what the comment above names, and takes the zero-width joiners U+200C and U+200D only
  # where a script spells with them, by Unicode's own context rules (RFC 5892's CONTEXTJ): after
  # a virama, or between letters that join, as Persian and Hindi write (ID-NEW-53). Between Latin
  # letters, or between the people of a family emoji, a joiner hides or joins nothing a script
  # needs, and is refused. The person's call, 2026-10-09, a library over our own: the joiner rules
  # are the hard part and PRECIS has them right, where the earlier call took the joiners anywhere.
  # PRECIS is a validator here: the answer is kept as given, never its normalized form. Setup
  # steps keep their own rule for now (setup-blank's), a command needing no joiner at all.
  #
  # acme's questions both have patterns that already refuse these characters, so the scenarios
  # take a question with none. A command written here cannot hold an invisible character, which
  # T-32's gate refuses in any tracked file, so {U+XXXX} in a command is the character it names.
  # new, check and adopt read answers through one check; adopt's is held by its unit tests.
  @ID-NEW-52 @answer-invisible
  Scenario Outline: new refuses an answer holding <what> with exit 2, naming the question and its code point
    Given the template "acme" whose question module has no pattern
    When itos-template runs with "new {template} made --stack go --answer name=blue-fox --answer module=example.com/blue{<code>}fox"
    Then it exits with code 2
    And its error output says "module"
    And its error output says "<code>"
    And the path "made" does not exist

    Examples:
      | what                           | code   |
      | an escape character            | U+001B |
      | a right-to-left override       | U+202E |
      | a Hangul filler                | U+3164 |
      | a joiner between Latin letters | U+200C |

  # A guard that the refusal stops where a script needs the joiner.
  @ID-NEW-53 @answer-invisible
  Scenario Outline: new takes an answer holding a joiner where <script> spells with it
    Given the template "acme" whose question module has no pattern
    When itos-template runs with "new {template} made --stack go --answer name=blue-fox --answer module=example.com/<word>"
    Then it exits with code 0
    And the folder "made" is a git repository with exactly 1 commit

    Examples:
      | script  | word              |
      | Persian | می{U+200C}خواهم   |
      | Hindi   | क्{U+200D}ष        |

  # bug-5: answer-invisible quotes an answer it does not take with %+q, escaping everything
  # outside ASCII, since Go counts a Hangul filler as printable and %q prints it as itself. Two
  # refusals still echo what the person typed unescaped: an --answer with no =, quoted with %q,
  # and a question name the template does not ask, written with no quoting at all, so a
  # right-to-left override in it reaches the terminal raw and can turn the rest of the line
  # around. Every refusal that echoes an answer or a question name the person gave quotes it as
  # NotTaken does, in internal/answer and in internal/cli alike. A name given twice is a name
  # the template asks, so it holds none of these.
  @ID-NEW-54 @bug-5
  Scenario Outline: new echoes <what> holding <code> escaped, never raw, with exit 2
    Given the template "acme"
    When itos-template runs with "new {template} made --stack go --answer name=blue-fox --defaults --answer <given>"
    Then it exits with code 2
    And its error output says "<escaped>"
    And the path "made" does not exist

    Examples:
      | what                       | code   | given           | escaped       |
      | an answer with no =        | U+3164 | blue{U+3164}fox | blue\u3164fox |
      | a question it does not ask | U+202E | na{U+202E}me=x  | na\u202eme    |

  # bug-6: the template as it was named is the one string a record holds that nothing vetted,
  # and new also prints it and writes it into the first commit message. go.yaml.in/yaml/v3 writes
  # a string starting with a tab and holding a newline as a block scalar it cannot read back
  # (go-yaml/yaml#660), so a record named so would stop update. new, check and adopt judge the
  # template name by the PRECIS rule an answer is judged by (answer-invisible, above), before any
  # clone: exit 2 naming the template and the character's code point, nothing written. The
  # person's call, 2026-10-10, over quoting around the library. The name is refused, never
  # normalized; a real path's spaces and letters outside ASCII stay taken (ID-NEW-65).
  @ID-NEW-64 @bug-6
  Scenario Outline: new refuses a template named with <what> with exit 2, naming its code point, and writes nothing
    When itos-template runs with "new acme{<code>}widget made --stack go --answer name=blue-fox --defaults"
    Then it exits with code 2
    And its error output says "template"
    And its error output says "<code>"
    And the path "made" does not exist

    Examples:
      | what                     | code   |
      | a tab                    | U+0009 |
      | a line feed              | U+000A |
      | a right-to-left override | U+202E |

  @ID-NEW-65 @bug-6
  Scenario: new takes a template whose path holds a space and a letter outside ASCII, and records it as named
    Given the template "acme" in a folder named "my templates/ácme"
    When itos-template runs with "new {template} made --stack go --answer name=blue-fox --defaults"
    Then it exits with code 0
    And the record in "made" names the template as "{template}"

  @ID-NEW-14 @slice-1
  Scenario: new refuses an answer that does not match its question's pattern with exit 2, and writes nothing
    Given the template "acme"
    When itos-template runs with "new {template} made --stack go --answer name=Blue_Fox --answer module=example.com/blue/fox"
    Then it exits with code 2
    And its error output says "name"
    And the path "made" does not exist

  @ID-NEW-15 @slice-1
  Scenario: new refuses a stack the manifest does not list with exit 2, naming it
    Given the template "acme"
    When itos-template runs with "new {template} made --stack rust --answer name=blue-fox --answer module=example.com/blue/fox"
    Then it exits with code 2
    And its error output says "rust"
    And the path "made" does not exist

  # A combination the template refuses is a check saying no (docs/CLI.md's
  # exit 1), not a usage error: the names are known, only together refused.
  @ID-NEW-16 @slice-1
  Scenario: new refuses a feature of another stack with exit 1, naming both
    Given the template "acme"
    When itos-template runs with "new {template} made --stack go --feature python/cli --answer name=blue-fox --answer module=example.com/blue/fox"
    Then it exits with code 1
    And its error output says "python/cli"
    And its error output says "go"
    And the path "made" does not exist

  # A feature's dependency is never brought in unasked: what is rendered is
  # what the command line says.
  @ID-NEW-17 @slice-1
  Scenario: new refuses a feature whose needed feature is not chosen with exit 1, naming both
    Given the template "acme"
    When itos-template runs with "new {template} made --stack go --feature web --answer name=blue-fox --answer module=example.com/blue/fox"
    Then it exits with code 1
    And its error output says "web"
    And its error output says "cli"
    And the path "made" does not exist

  @ID-NEW-18 @slice-1
  Scenario: new renders a feature with the feature it needs when both are chosen
    Given the template "acme"
    When itos-template runs with "new {template} made --stack go --feature cli --feature web --answer name=blue-fox --answer module=example.com/blue/fox"
    Then it exits with code 0
    And the file "made/web.txt" exists
    And the file "made/cli.txt" exists

  @ID-NEW-19 @slice-1
  Scenario: new refuses a template git cannot reach with exit 3, naming it, and writes nothing
    When itos-template runs with "new nosuch-template made --stack go --answer name=blue-fox --answer module=example.com/blue/fox"
    Then it exits with code 3
    And its error output says "nosuch-template"
    And the path "made" does not exist

  # bug-4: we print the name we were given and git's own error straight into the
  # exit-3 message, so a URL whose userinfo holds a credential puts that credential in
  # the error output, in a terminal and in a CI log, before any project exists. git
  # redacts it in its own fatal line; we do not. The name is still named, as ID-NEW-19
  # holds, only without its userinfo. 127.0.0.1 on a closed port refuses at once, so the
  # run needs no network and sends the token nowhere.
  @ID-NEW-41 @bug-4
  Scenario: a template URL's credential never reaches new's error output
    When itos-template runs with "new https://x-access-token:ghp_EXAMPLETOKENNOTREAL@127.0.0.1:1/acme.git made --stack go --answer name=blue-fox --answer module=example.com/blue/fox"
    Then it exits with code 3
    And its error output does not say "ghp_EXAMPLETOKENNOTREAL"
    And its error output says "127.0.0.1:1/acme.git"
    And the path "made" does not exist

  # ADR-0034: the itos setup a made project needs is the template's own declaration, a root
  # setup step naming itos init --agent-rules, through the setup steps ADR-0007 decided. The
  # person sees it before it runs, and a template that does not use itos lists no such step and
  # its made projects get no itos at all. The generator names no itos, so itos-template stays
  # runnable on its own.
  #
  # What is left to pin here is what new-steps does not: that a made project with the step run
  # is a working itos project, judged by itos's own check and not by our reading of three files.
  # new runs no step (new-steps), so the scenario runs the steps new printed itself, in the made
  # folder, as the person would. q-43, the person's call 2026-10-09: this over a slice making
  # new run them under --trust first, which is the idea new-trust; with nothing run by new, what
  # a step that cannot run leaves is no longer new's to say, and the scenario that pinned it is
  # gone.
  #
  # The step runs each line new printed through sh, in the made folder, as a person pastes it
  # into a POSIX shell, so the quoting new-steps prints is what is proved. It needs a real itos
  # on the PATH, and the platform jobs run every scenario on Linux, macOS and Windows, so they
  # install the same pinned itos action the ci job does; the scenario never skips without one,
  # which would let the gate pass by not running. It needs no network: itos init pins the newest
  # release, and where the release server cannot be reached it pins nothing and says so, which
  # itos config check still passes.
  @ID-NEW-42 @new-itos-setup
  Scenario: with the printed step run the made project is a sound itos project
    Given the template "acme" whose root lists the setup step "itos init --agent-rules"
    When itos-template runs with "new {template} made --stack go --answer name=blue-fox --answer module=example.com/blue/fox"
    And the setup steps it printed are run in the folder "made"
    Then itos config check passes in the folder "made"
    And the ledger of "made" has the task "T-1" titled "Adopt itos"

  # ADR-0007 decided that a template, not the generator, drives what a made project needs set
  # up, so the generator names no itos and no stack's hook tool. This is that decision with the
  # running deferred: new prints the steps and the person runs them.
  #
  # Printing rather than running is the better default and is not only a smaller first cut. A
  # step is a template's code, and running a template's code because a flag said so is how a
  # clone of an unfamiliar repository ends up executing something it never chose to. new already
  # asks before it writes a project; it does not get to decide to execute for the person too.
  # Copier's --trust is the shape of that, and it can come later under a name that says what it
  # risks. Until then nothing here runs anything, so there is no tree to leave clean and no
  # question of a step failing halfway.
  #
  # A step is a list of words, as a check is, not a shell string: the person is meant to read it
  # and copy it, and a word list is unambiguous where a quoted string is not. [sh, -c, "…"] is
  # there for a step that genuinely needs a shell, as it is for a check.
  #
  # Each word has the manifest's literals replaced by the values the person gave, exactly as a
  # check's words do. That is a substitution and nothing is asked here: a manifest question has
  # an answer, and both words are used in this file, so a scenario about replacing a literal by
  # an answer is easy to misread as a question being put to the person. It is not.
  #
  # Steps are printed where the person will see them: on stdout beside what was made, and on
  # stderr under --json, where rule 29 keeps the object alone.
  #
  # The manifest holds them from version 5, as setup on the top (the root), on each stack and on
  # each feature, a list of steps each a list of words; version 4 refuses the key, so a template
  # written for 5 is refused by an earlier itos-template rather than misread. They print in the
  # order checks run: the root's, then the stack's, then the features'. A step given here as one
  # string is its words split at the spaces; ID-NEW-48 gives a word that holds one.
  #
  # A step prints one to a line, its words joined by a space and each quoted for a POSIX shell: a
  # word of only letters, digits and @%+=:,./_- prints as it is, an empty one as '', any other in
  # single quotes, a quote inside it written '"'"'. What is pasted into sh, bash or zsh is then
  # the step's own words, not a shell's reading of them. The person's call, 2026-10-09: our own
  # quoting over al.essio.dev/pkg/shellescape, whose Quote is these same ten lines, and a rapid
  # property that any word, quoted and run through the real sh, comes back byte for byte, which
  # proves ours as hard as the library is proved. cmd.exe and PowerShell quote otherwise; a
  # template meaning to set up on Windows writes a step whose words need no quoting.
  #
  # Quoting cannot make a control character safe to print: a step is the template's code, the
  # template not yet trusted, and an escape sequence in a word can make the terminal show a step
  # other than the one pasted. So the manifest refuses a step word holding any control character,
  # tab and line endings included, as it refuses any other manifest it cannot read, before
  # anything is written (ID-NEW-49). Its error says control character, since a manifest of
  # version 4 is already refused for holding setup at all, and naming the key would hold either
  # way.
  @ID-NEW-44 @new-steps
  Scenario: new prints the setup steps the chosen branches declare, the root's first
    Given the template "acme" whose root lists the setup step "git config core.hooksPath tools/hooks/pre-commit" and whose stack go lists the setup step "go mod download"
    When itos-template runs with "new {template} made --stack go --answer name=blue-fox --defaults"
    Then it exits with code 0
    And its standard output says "git config core.hooksPath tools/hooks/pre-commit"
    And its standard output says "go mod download"
    And the first line of the setup steps it printed is the root's

  # The step printed is the step this project would run, not one naming the template's literal.
  # Nothing is asked: the words are rewritten, and the person reads them.
  @ID-NEW-45 @new-steps
  Scenario: a setup step printed for a project names that project's own paths
    Given the template "acme" whose root lists the setup step "go build ./cmd/acme-widget"
    When itos-template runs with "new {template} made --stack go --answer name=blue-fox --defaults"
    Then it exits with code 0
    And its standard output says "go build ./cmd/blue-fox"
    And its standard output does not say "acme-widget"

  @ID-NEW-46 @new-steps
  Scenario: with --json the object is alone on stdout and the steps go to the error output
    Given the template "acme" whose root lists the setup step "git config core.hooksPath tools/hooks/pre-commit"
    When itos-template runs with "new {template} made --stack go --answer name=blue-fox --defaults --json"
    Then it exits with code 0
    And its standard output does not say "hooksPath"
    And its error output says "hooksPath"

  # A template that needs nothing set up says nothing about it, so the output stays the
  # output it was before this existed.
  @ID-NEW-47 @new-steps
  Scenario: a template declaring no setup step prints nothing about setup
    Given the template "acme"
    When itos-template runs with "new {template} made --stack go --answer name=blue-fox --defaults"
    Then it exits with code 0
    And its standard output does not say "setup"
    And its error output does not say "setup"

  @ID-NEW-48 @new-steps
  Scenario: a setup step's word holding a space prints quoted, so the step pastes as one word
    Given the template "acme" whose root lists the setup step with the words "sh", "-c" and "go mod download && go vet ./..."
    When itos-template runs with "new {template} made --stack go --answer name=blue-fox --defaults"
    Then it exits with code 0
    And its standard output says "sh -c 'go mod download && go vet ./...'"

  @ID-NEW-49 @new-steps
  Scenario: new refuses a manifest whose setup step holds a control character with exit 2, and writes nothing
    Given the template "acme" whose root lists a setup step whose word holds an escape character
    When itos-template runs with "new {template} made --stack go --answer name=blue-fox --defaults"
    Then it exits with code 2
    And its error output says "itos-template.yaml"
    And its error output says "setup"
    And its error output says "control character"
    And the path "made" does not exist

  # setup-invisible: refusing control characters leaves the ones that print as nothing or move
  # the text around them. A format character (Unicode Cf: U+202E right-to-left override, U+200B
  # zero-width space, U+FEFF and their kin) is no control, yet can make a printed step read
  # otherwise than the bytes a shell runs, the Trojan Source attack (CVE-2021-42574), and the
  # line and paragraph separators U+2028 and U+2029 (Zl, Zp) break a line where a terminal or an
  # editor honours them though they are no line ending of Cc. Quoting leaves all of them in
  # place. So the manifest refuses them in a step word as it refuses a control character, every
  # problem at once and each with its line, before anything is written, its message naming the
  # character by its code point, since the character itself would print as nothing.
  #
  # Refusing over showing it escaped: the person's call, 2026-10-09. A step is the template's
  # code, a command has no use for an invisible character, and a template that holds one is
  # better told than rendered around. The ones an answer brings into a step after substitution
  # stay setup-answer-controls'.
  @ID-NEW-50 @setup-invisible
  Scenario Outline: new refuses a manifest whose setup step holds <what> with exit 2, naming its code point
    Given the template "acme" whose root lists a setup step whose word holds the character <code>
    When itos-template runs with "new {template} made --stack go --answer name=blue-fox --defaults"
    Then it exits with code 2
    And its error output says "itos-template.yaml"
    And its error output says "setup"
    And its error output says "<code>"
    And the path "made" does not exist

    Examples:
      | what                      | code   |
      | a right-to-left override  | U+202E |
      | a zero-width space        | U+200B |
      | a line separator          | U+2028 |

  # setup-blank: Cf, Zl and Zp leave characters drawn as nothing that are letters or marks to
  # Unicode: the Hangul fillers U+115F, U+1160, U+3164 and U+FFA0 (Lo), the combining grapheme
  # joiner U+034F (Mn) and the variation selectors (Mn). Unicode lists all of them, with the
  # format characters, as Default_Ignorable_Code_Point: what a renderer shows nothing for when it
  # has no glyph, and what it may show nothing for when it does. So the manifest refuses a step
  # word holding any default ignorable code point, Cf, Unicode's Other_Default_Ignorable_Code_Point
  # and Variation_Selector from Go's unicode tables, beside Cc, Zl and Zp, with the same message
  # naming the code point, setup-invisible's.
  #
  # The person's call, 2026-10-09: Unicode's set, a standard that grows with Unicode and is named
  # in Go's tables, over a list of our own, and over refusing every character outside ASCII,
  # which would refuse a step echoing an accented word or naming a path that holds one. The set
  # lives in one place so the answers that answer-invisible refuses are the same characters.
  #
  # The set holds the marks many emoji are built from: U+FE0F after a heart or a check mark, and
  # the joiner U+200D, Cf and so refused since setup-invisible, between the people of a family.
  # Such an emoji is refused with them, in a step and in an answer alike: the person's call,
  # 2026-10-09, over an exception for a selector or a joiner following an emoji, which would need
  # the Extended_Pictographic data Go's tables lack (rivo/uniseg, or a table of ours), and over
  # strict steps beside lenient answers. A template writes the emoji without its selector, which
  # most terminals draw the same.
  @ID-NEW-51 @setup-blank
  Scenario Outline: new refuses a manifest whose setup step holds <what>, drawn as nothing, with exit 2, naming its code point
    Given the template "acme" whose root lists a setup step whose word holds the character <code>
    When itos-template runs with "new {template} made --stack go --answer name=blue-fox --defaults"
    Then it exits with code 2
    And its error output says "itos-template.yaml"
    And its error output says "setup"
    And its error output says "<code>"
    And the path "made" does not exist

    Examples:
      | what                          | code   |
      | a Hangul filler               | U+3164 |
      | the combining grapheme joiner | U+034F |
      | a variation selector          | U+FE0F |

  # slice-3 (the idea scenario-gaps): what only tests outside the domain held
  # after T-9 (decision 19), each scenario reading the exit code, the rule
  # --json names (the contract, docs/CLI.md) and what the message names,
  # never a whole sentence.
  #
  # The fixture template "tangle" is built from testdata like acme: main
  # holds itos-template.yaml (the stack go, its features a, b and c, none
  # needing another, and acme's question name), notes.txt with the lines
  # one, two and three, and run.sh, executable; stack/go starts from main;
  # go/a, go/b and go/c each start from stack/go, go/a changing the line one
  # to ONE, go/b the line three to THREE, and go/c the line one to uno.

  # git merges two branches that each changed one file: a three-way merge,
  # which needs both changes kept.
  @ID-NEW-20 @slice-3
  Scenario: new merges two features that change different lines of one file, keeping both
    Given the template "tangle"
    When itos-template runs with "new {template} made --stack go --feature a --feature b --answer name=blue-fox"
    Then it exits with code 0
    And the file "made/notes.txt" contains "ONE"
    And the file "made/notes.txt" contains "THREE"

  @ID-NEW-21 @slice-3
  Scenario: new refuses features whose branches conflict with exit 1, naming the branch and the file, and writes nothing
    Given the template "tangle"
    When itos-template runs with "new {template} made --stack go --feature a --feature c --answer name=blue-fox --json"
    Then it exits with code 1
    And its JSON output names the problem "merge-conflict"
    And its error output says "go/c"
    And its error output says "notes.txt"
    And the path "made" does not exist

  # On every system, windows too, whose file system has no execute bit: the
  # fixture records run.sh as executable in git whatever the checkout's file
  # system says.
  @ID-NEW-22 @slice-3
  Scenario: the project's first commit records a file the template holds as executable as executable
    Given the template "tangle"
    When itos-template runs with "new {template} made --stack go --answer name=blue-fox"
    Then it exits with code 0
    And the first commit of "made" records "run.sh" as executable
    And the first commit of "made" records "notes.txt" as not executable

  @ID-NEW-23 @slice-3
  Scenario: the project's first commit is by whoever git says the person is
    Given the template "acme"
    When itos-template runs with "new {template} made --stack go --answer name=blue-fox --defaults"
    Then it exits with code 0
    And the first commit of "made" is by "itos-template features"

  @ID-NEW-24 @slice-3
  Scenario: new refuses a template holding a submodule with exit 1, naming it
    Given the template "acme" whose branch "stack/go" holds a submodule at "vendor/lib"
    When itos-template runs with "new {template} made --stack go --answer name=blue-fox --defaults --json"
    Then it exits with code 1
    And its JSON output names the problem "template-defect"
    And its error output says "vendor/lib"
    And the path "made" does not exist

  # Each refusal of what the command line asks for, its exit code and its
  # rule; nothing is written.
  @ID-NEW-25 @slice-3
  Scenario Outline: new refuses what the command line gets wrong with its code and its rule
    Given the template "acme"
    When itos-template runs with "new {template} made <arguments> --json"
    Then it exits with code <code>
    And its JSON output names the problem "<rule>"
    And its error output says "<named>"
    And the path "made" does not exist

    Examples:
      | arguments                                                          | code | rule                | named      |
      | --answer name=blue-fox --defaults                                  | 2    | stack-missing       | --stack    |
      | --stack rust --answer name=blue-fox --defaults                     | 2    | stack-unknown       | rust       |
      | --stack go --feature nosuch --answer name=blue-fox --defaults      | 2    | feature-unknown     | nosuch     |
      | --stack go --feature python/cli --answer name=blue-fox --defaults  | 1    | feature-other-stack | python/cli |
      | --stack go --feature web --answer name=blue-fox --defaults         | 1    | feature-needs       | cli        |
      | --stack go --answer name --defaults                                | 2    | answer-malformed    | name       |
      | --stack go --answer colour=red --answer name=blue-fox --defaults   | 2    | answer-unknown      | colour     |
      | --stack go --answer name=blue-fox --answer name=red-fox --defaults | 2    | answer-twice        | name       |
      | --stack go --answer name=Blue_Fox --defaults                       | 2    | answer-malformed    | Blue_Fox   |
      | --stack go --answer module=example.com/blue/fox                    | 2    | answer-missing      | name       |

  # Without a terminal every missing answer is a problem of its own: --json
  # lists each, as stderr gives each its line.
  @ID-NEW-26 @slice-3
  Scenario: --json lists every missing answer as a problem of its own
    Given the template "acme"
    When itos-template runs with "new {template} made --stack go --json"
    Then it exits with code 2
    And its JSON output names the problems "answer-missing" and "answer-missing"

  # What a template gets wrong, each its code and rule.
  @ID-NEW-27 @slice-3
  Scenario Outline: new refuses a template that is not one it can render with its code and its rule
    Given the template "acme" <defect>
    When itos-template runs with "new {template} made --stack go --answer name=blue-fox --defaults --json"
    Then it exits with code <code>
    And its JSON output names the problem "<rule>"
    And its error output says "<named>"
    And the path "made" does not exist

    Examples:
      | defect                                                           | code | rule                    | named               |
      | whose root branch holds no itos-template.yaml                    | 2    | manifest-missing        | itos-template.yaml  |
      | whose manifest has the key "colour"                              | 2    | manifest-invalid        | colour              |
      | whose branch "stack/go" is missing                               | 2    | manifest-branch-missing | stack/go            |
      | whose branch "stack/go" holds the file ".itos-template.yaml"     | 1    | template-defect         | .itos-template.yaml |
      | whose branch "stack/go" holds "acme-widget.md" and "blue-fox.md" | 2    | answer-name             | blue-fox.md         |

  @ID-NEW-28 @slice-3
  Scenario: new refuses a template with no commit with exit 2, saying it has no manifest to read
    Given an empty git repository "bare-template"
    When itos-template runs with "new bare-template made --stack go --answer name=blue-fox --defaults --json"
    Then it exits with code 2
    And its JSON output names the problem "manifest-missing"
    And the path "made" does not exist

  @ID-NEW-29 @slice-3
  Scenario: new refuses a folder that is a file with exit 1, naming it, and leaves it as it was
    Given the template "acme"
    And a file "made"
    When itos-template runs with "new {template} made --stack go --answer name=blue-fox --defaults --json"
    Then it exits with code 1
    And its JSON output names the problem "folder-not-empty"
    And its error output says "made"
    And the file "made" exists

  @ID-NEW-30 @slice-3
  Scenario: new refuses to run without git with exit 3, saying to install it
    Given the template "acme"
    When itos-template runs with no git on the PATH with "new {template} made --stack go --answer name=blue-fox --defaults --json"
    Then it exits with code 3
    And its JSON output names the problem "git-missing"
    And the path "made" does not exist

  # git guesses an identity from the machine where it can, which differs by
  # system; "git knowing no one" sets user.useConfigOnly, so git refuses to
  # guess everywhere.
  @ID-NEW-31 @slice-3
  Scenario: new refuses to commit when git knows no one with exit 3, saying how to tell it
    Given the template "acme"
    When itos-template runs with git knowing no one with "new {template} made --stack go --answer name=blue-fox --defaults --json"
    Then it exits with code 3
    And its JSON output names the problem "git-identity"
    And its error output says "user.name"
    And the path "made" does not exist

  # bug-1, found by T-12's property TestCaseFormsAreDistinct: a case-forms
  # literal must have five different forms, or two of them map one string to
  # two answers and the first wins, a Pascal use rendering in camel case with
  # no warning. A first word starting with a digit makes camel and Pascal
  # one string; words of digits alone make snake and upper snake one too.
  # The manifest checks the promise itself, so a later form is held to it
  # as well, and says which forms collide and how to fix the literal.
  @ID-NEW-32 @bug-1
  Scenario Outline: new refuses a case-forms literal whose forms are not five different strings with exit 2, naming them
    Given the template "acme" whose question "name" has the literal "<literal>"
    When itos-template runs with "new {template} made --stack go --answer name=blue-fox --defaults"
    Then it exits with code 2
    And its error output says "<literal>"
    And its error output says "<collides>"
    And the path "made" does not exist

    Examples:
      | literal  | collides |
      | 2fa-code | 2faCode  |
      | 1-2      | 1_2      |

  # bug-2, found by T-12's property TestRenderIsDeterministic: render.Plan
  # walked a map, so when answers make a file's name the folder of others,
  # which clash the refusal named varied from run to run, and decision 3
  # needs a render, a refusal included, the same every time. It names every
  # clash, in path order, as new names every missing answer at once.
  @ID-NEW-33 @bug-2
  Scenario: new refuses answers that name a file as a folder with exit 2, naming every clash
    Given the template "acme" whose branch "stack/go" holds the files "acme-widget", "blue-fox/a.txt" and "blue-fox/b.txt"
    When itos-template runs with "new {template} made --stack go --answer name=blue-fox --defaults"
    Then it exits with code 2
    And its error output says "blue-fox/a.txt"
    And its error output says "blue-fox/b.txt"
    And the path "made" does not exist

  # bug-8, found by T-53's secure-by-design audit (decision 41): a made
  # project is written to whatever disk the person's machine has, and many
  # (NTFS, HFS+, APFS) file two names that differ only by case or Unicode
  # accent form as one file. render.Plan checked the rendered names as exact
  # strings, so two such names passed and new wrote one over the other. Plan
  # now refuses names that are one file once case and normalization are
  # ignored, naming both. The refusal is the render's, not the disk's, so it
  # holds on every platform without a case-folding disk to run on: here
  # "acme-widget" is the answer blue-fox and "Blue-Fox" its own name, one file
  # where case does not count.
  @ID-NEW-66 @bug-8
  Scenario: new refuses answers that name two files one file where case does not count, naming both
    Given the template "acme" whose branch "stack/go" holds the files "acme-widget" and "Blue-Fox"
    When itos-template runs with "new {template} made --stack go --answer name=blue-fox --defaults"
    Then it exits with code 2
    And its error output says "acme-widget"
    And its error output says "Blue-Fox"
    And the path "made" does not exist

  # bug-11: render.Path refuses an element NTFS, FAT or HFS+ would resolve to
  # the .git folder (bug-8), and an answer can make one where the template's
  # own tree holds none. git refuses a .git spelling in a tree it adds or
  # checks out, but new reads the template without a checkout and builds each
  # name by replacing literals, so ".acme-widget." with the answer git is
  # ".git.": Windows drops the trailing period and writes .git, which git init
  # then keeps, with any hook in it, for new's own commit to run. Nothing is
  # written: the refusal comes before the folder is made. The refusal is the
  # render's, so it holds on every platform; the fixture's file reaches the
  # branch even on Windows, whose disk cannot hold the name, and the scenario
  # is never skipped there.
  @ID-NEW-67 @bug-11
  Scenario: new refuses an answer that makes a name a file system resolves to .git, writing nothing
    Given the template "acme" whose branch "stack/go" holds the file ".acme-widget./hooks/post-commit" with the line "echo hook"
    When itos-template runs with "new {template} made --stack go --answer name=git --defaults"
    Then it exits with code 2
    And its error output says ".git."
    And the path "made" does not exist

  # slice-5 (strict-yaml; docs/CONFIG.md rule 1, decision 22): a manifest is
  # JSON data written as YAML, and comes from any template git can clone, so
  # it is read strictly. What JSON cannot say is refused as a manifest
  # problem, exit 2, naming what was found: a custom tag can make a reader
  # build any object, an alias can expand without bound, a merge key's
  # overrides surprise, a second document is not read, and a key given twice
  # keeps one value silently. What JSON can say reads the same however it is
  # written, so a tool may write JSON into itos-template.yaml. The record,
  # .itos-template.yaml, is read by the same reader once a command reads it
  # (update, adopt). Each variant is a file of features/testdata, acme's
  # manifest with the one change its row names.
  @ID-NEW-34 @slice-5
  Scenario Outline: new refuses a manifest using what JSON cannot say with exit 2, naming it
    Given the template "acme" whose manifest is acme's <change>
    When itos-template runs with "new {template} made --stack go --answer name=blue-fox --defaults"
    Then it exits with code 2
    And its error output says "itos-template.yaml"
    And its error output says "<named>"
    And the path "made" does not exist

    Examples:
      | change                                                                   | named    |
      | with the custom tag !foo before the literal of the question name         | !foo     |
      | with the anchor &shared on the stack go's checks and *shared in python's | shared   |
      | with a merge key, <<, bringing the stack go's keys into python's         | <<       |
      | followed by a second document, after a line ---                          | document |

  # yaml.v3 already refuses a key given twice, and reads a manifest written
  # as JSON, so ID-NEW-36 and ID-NEW-35 hold before slice-5; they stay
  # scenarios so the strict reader keeps them, and are the two of the slice
  # that show no red first.
  @ID-NEW-36 @slice-5
  Scenario: new refuses a manifest giving a key twice with exit 2, naming it
    Given the template "acme" whose manifest is acme's with the key stacks given twice
    When itos-template runs with "new {template} made --stack go --answer name=blue-fox --defaults"
    Then it exits with code 2
    And its error output says "stacks"
    And the path "made" does not exist

  @ID-NEW-35 @slice-5
  Scenario: new reads a manifest written as JSON as the same manifest
    Given the template "acme" whose manifest is acme's written as JSON
    When itos-template runs with "new {template} made --stack go --feature cli --answer name=blue-fox --defaults"
    Then it exits with code 0
    And the file "made/cmd/blue-fox/main.go" exists
    And the file "made/cli.txt" exists
    And the record in "made" names the stack "go" and the features "cli"

  # slice-6 (new-first-commit-rules): new commits the render as the made
  # project's first commit, and a template that holds its projects to commit
  # rules (itos, or any commit lint) judges that commit on the project's
  # first push, when its CI has no green run to start from: today's message,
  # a chore with no footer, fails a rule that asks a chore for a Task footer.
  # The template knows its own rules, so its manifest gives the message, from
  # version 4: first_commit, the whole message (its header, a body and its
  # footers), the literals in it replaced by the answers as a file's contents
  # are. The person's call, 2026-10-07, over itos starting a project's rules
  # after its root commit, which would need itos to change and would help
  # itos's rules alone. A message with no header line refuses the manifest.
  # Without first_commit the message stays today's, so a template written
  # for an earlier version renders as it did.
  @ID-NEW-37 @slice-6
  Scenario: the manifest's first commit message, its literals replaced, is the made project's first commit's
    Given the template "acme" whose manifest gives the first commit the message "chore: start acme-widget" with the footer "Task: T-1"
    When itos-template runs with "new {template} made --stack go --answer name=blue-fox --defaults"
    Then it exits with code 0
    And the first commit of "made" has the header "chore: start blue-fox"
    And the first commit of "made" has the footer "Task: T-1"

  # The message today's slice-1 gives; it holds before slice-6, and stays so
  # a template without first_commit keeps rendering as it did.
  @ID-NEW-38 @slice-6
  Scenario: without a first commit message in the manifest the made project's first commit keeps its message
    Given the template "acme"
    When itos-template runs with "new {template} made --stack go --answer name=blue-fox --defaults"
    Then it exits with code 0
    And the first commit of "made" has the header "chore: make the project from its template"

  @ID-NEW-39 @slice-6
  Scenario: new refuses a manifest whose first commit message has no header with exit 2
    Given the template "acme" whose manifest gives the first commit the message "" with the footer "Task: T-1"
    When itos-template runs with "new {template} made --stack go --answer name=blue-fox --defaults"
    Then it exits with code 2
    And its error output says "first_commit"
    And the path "made" does not exist

  # bug-3, found with slice-6: new committed first_commit with git commit -m,
  # which follows the person's commit.cleanup; set to strip, git dropped each
  # line starting with #, so the message the template's commit rules judged
  # differed from the manifest's on one machine and not another. new gives
  # git the cleanup itself, keeping every line but trailing whitespace.
  @ID-NEW-40 @bug-3
  Scenario: the first commit keeps a line starting with # whatever git's commit.cleanup says
    Given the template "acme" whose manifest gives the first commit the message "chore: start acme-widget" with the body line "# Notes" and the footer "Task: T-1"
    When itos-template runs with git's commit.cleanup set to strip with "new {template} made --stack go --answer name=blue-fox --defaults"
    Then it exits with code 0
    And the first commit of "made" has the body line "# Notes"

  # slice-22 (issue #14): a file a tool writes, a lockfile above all, cannot be merged. Two sibling
  # features that each add a dependency each carry the lockfile their branch's install wrote, and
  # git's merge of the two conflicts in it; no branch of the template can resolve that, since the
  # two siblings share none. The person's call, 2026-12-07: itos-template writes the lockfile
  # again at render. So the manifest, from version 6, lists generated files on the top (the root),
  # on a stack or on a feature: each a path in the render and the command that writes it, a list of
  # words run with no shell, the literals replaced, as a check is (decision 15). A combination's
  # entries are the root's, then its stack's, then its features' in the manifest's order. While
  # the chosen branches merge, a conflict confined to listed paths takes the side already merged;
  # a conflict in any other path is still a defect of the template, refused as ID-NEW-21 refuses
  # it. Once the render is written, each entry's command runs in its top folder, in that order, on
  # every render that lists it, conflict or not, and what it wrote is part of the first commit. The
  # command is the template's code and may need the network (pnpm asks its registry): new prints
  # each command as it runs it, on stdout, or on stderr under --json as the setup steps are, so
  # nothing of the template's runs unseen (decision 7). A command that cannot start or exits other
  # than 0 refuses the render, naming the path and the command, and leaves nothing behind.
  #
  # A path may meet only one entry in a combination: one the root lists is listed nowhere else,
  # one a stack lists is listed on none of its features, and two features of one stack list
  # different paths. Two stacks may each list the same path, each with its own command.
  #
  # The fixture "tangle" (above) in the variant "with generated deps": its manifest of version 6,
  # stack go listing the generated file deps.lock written by the command lockgen; stack/go adds
  # deps/base.txt; go/a, go/b and go/c each add a dependency, deps/alpha.txt, deps/beta.txt and
  # deps/gamma.txt, and each rewrites deps.lock as lockgen would on that branch, so any two of them
  # conflict in deps.lock (go/a and go/c in notes.txt as well). lockgen is a program the steps put
  # on the PATH on every system, Windows too: it writes deps.lock in the folder it runs in, the
  # line "# written by lockgen" and then the name of each file in deps/, sorted, without its .txt;
  # given --fail it writes nothing, says "lockgen failed" on stderr and exits 1.
  @ID-NEW-68 @slice-22 @wip
  Scenario: new renders two sibling features that each change a generated file, and commits what its command wrote
    Given the template "tangle" with generated deps
    When itos-template runs with "new {template} made --stack go --feature a --feature b --answer name=blue-fox"
    Then it exits with code 0
    And the file "made/deps.lock" contains "# written by lockgen"
    And the file "made/deps.lock" contains "alpha"
    And the file "made/deps.lock" contains "beta"
    And no text file of the project in "made" contains "<<<<<<<"
    And the folder "made" is a git repository with exactly 1 commit
    And the working tree of "made" has no changes

  @ID-NEW-69 @slice-22 @wip
  Scenario: new runs a generated file's command on a render with no conflict too, and prints it
    Given the template "tangle" with generated deps
    When itos-template runs with "new {template} made --stack go --answer name=blue-fox"
    Then it exits with code 0
    And the file "made/deps.lock" contains "# written by lockgen"
    And its standard output says "lockgen"

  @ID-NEW-70 @slice-22 @wip
  Scenario: a conflict outside the generated files is still refused with exit 1, naming the file, and nothing is written
    Given the template "tangle" with generated deps
    When itos-template runs with "new {template} made --stack go --feature a --feature c --answer name=blue-fox --json"
    Then it exits with code 1
    And its JSON output names the problem "merge-conflict"
    And its error output says "notes.txt"
    And its error output does not say "deps.lock"
    And the path "made" does not exist

  @ID-NEW-71 @slice-22 @wip
  Scenario: a generated file's command that fails refuses the render with exit 1, naming the file and the command, and leaves nothing
    Given the template "tangle" with generated deps written by "lockgen --fail"
    When itos-template runs with "new {template} made --stack go --feature a --feature b --answer name=blue-fox --json"
    Then it exits with code 1
    And its JSON output names the problem "generate-failed"
    And its error output says "deps.lock"
    And its error output says "lockgen --fail"
    And the path "made" does not exist

  @ID-NEW-72 @slice-22 @wip
  Scenario: new refuses a manifest of version 5 that lists generated files with exit 2, naming the key
    Given the template "tangle" with generated deps, its manifest of version 5
    When itos-template runs with "new {template} made --stack go --answer name=blue-fox"
    Then it exits with code 2
    And its error output says "generated"
    And the path "made" does not exist

  @ID-NEW-73 @slice-22 @wip
  Scenario: new refuses a manifest whose root and stack both list one generated file with exit 2, naming it
    Given the template "tangle" with generated deps, its root listing "deps.lock" too
    When itos-template runs with "new {template} made --stack go --answer name=blue-fox"
    Then it exits with code 2
    And its error output says "generated"
    And its error output says "deps.lock"
    And the path "made" does not exist
