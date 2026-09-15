# {{PROJECT_NAME}}

Brief description of this project.

## Environment

This project uses [direnv](https://direnv.net/) with `layout pyproject` to create
and activate a local Python virtualenv under `.direnv/`. After cloning, `cd`
into the directory and run `direnv allow` (once the layout is installed in your
direnv lib).

## Dependencies

Direct dependencies are listed unversioned in `requirements-minimal.txt`.
Pinned transitive deps live in `requirements.txt`.

Typical workflow:

1. Add a package name (no version) to `requirements-minimal.txt`
2. `pip install -r requirements-minimal.txt`
3. `freeze-requirements` (on `PATH` from `scripts/`) to regenerate `requirements.txt`

## Tooling

The virtualenv includes pytest, Black, flake8, mypy, and Python LSP helpers.
Tool settings live in `pyproject.toml`. Run `lint` (on `PATH` from `scripts/`)
to run Black, flake8, optional secrets scanners, and mypy. Run
`detect-secrets scan` yourself when you want a baseline (`.secrets.baseline`
is gitignored).

Commits run `lint --check` through the installed `githooks/pre-commit` hook.
Use `git commit --no-verify` to bypass it.
