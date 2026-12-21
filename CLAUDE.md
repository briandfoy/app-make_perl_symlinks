# App::make_perl_symlinks

A command-line program that makes symlinks such as `perl5.40.3`,
`cpan5.40.3` and `perl-latest` for all the perls under `/usr/local/perls`.
The links go in `~/bin/perls`.

This file is in the repo but not in the distribution; `MANIFEST.SKIP` skips
it.

## Layout

* `script/make_perl_symlinks` is the whole program, with its own pod.
* `lib/App/make_perl_symlinks.pm` is a placeholder that gives the distribution
  a name and a version. `$VERSION` lives here. Don't move code into it.
* `Makefile.PL` is a modulino. Run it to build, or `require` it and call
  `arguments` to get the `WriteMakefile` data. Its `libscan` override is there
  to silence a warning about `README.pod`.
* `t/` holds the tests. `t/test_manifest` (Test::Manifest) sets which tests
  `make test` runs, so a new test file must be added there.
* `t/script.t` runs the program on a fake tree of perls in a temporary
  directory. The fake perls are shell scripts, so it skips on Windows.
* `xt/changes.t` is an author test for `Changes`.
* `MANIFEST` lists the files in the distribution. Add new files to it.
* `Changes` is written at release time.
* The GitHub workflows come from https://github.com/briandfoy/github_workflows.

## Perl and prerequisites

* The minimum perl is v5.44 (`MIN_PERL_VERSION` in `Makefile.PL`, `use v5.44`
  in the script), where the extended character class `(?[ ])` in `_message`
  is no longer experimental.
* Antsy supplies the terminal colors. Since 0.908 it doesn't export `reset`;
  a bare `reset` is Perl's builtin. Use `reset_all`, which is why
  `Makefile.PL` requires Antsy 0.908.
* Term::ReadKey gives the terminal width. Without a terminal, the program
  uses 80 columns.

## Running it

* `prove -l t` runs the tests. So do `perl Makefile.PL` and `make test`.
  `t/script.t` runs the program with the perl that runs the tests, so use a
  `prove` whose perl has the prerequisites. `make test` uses the perl that
  ran `Makefile.PL`.
* The program changes `~/bin/perls` and removes dead links there. To try it,
  give it a scratch directory as the second argument:
  `perl script/make_perl_symlinks /usr/local/perls /some/scratch/dir`.
  With only one argument, it still uses `~/bin/perls`.
* It runs `perl -v` for each perl it finds.
* `DEBUG=1` prints each step on its own line.

## Style

* Indent with tabs. Closing braces are indented to the level of the block they
  close.

## Git

* Claude may commit when a person tells it to
