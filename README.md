# pyproject-direnv-recipe

Personal [direnv](https://direnv.net/) layout recipe (`layout pyproject`) that wraps stdlib `layout python` and one-shot bootstraps a new Python project to my preferences (venv + pip, requirements-minimal workflow, tool config, etc.).

Install by symlinking the lib script into `~/.config/direnv/lib/`. Usage in a project `.envrc`:

```bash
layout pyproject          # or: layout pyproject python3.14
```

Design details were locked in a grilling session; implementation still TBD.

## Likely follow-ups

Parked for later (no design detail yet):

- Wrapper script to standardize how tests are run
- Rules/conventions files so agents do things my way
- Wrapper script to run all Python linters
- Git commit hook to run linters and tests and block commits on failure (must be bypassable)
