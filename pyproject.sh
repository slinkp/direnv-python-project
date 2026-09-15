# direnv lib: layout pyproject
# Symlink into ~/.config/direnv/lib/pyproject.sh
#
# Recipe: https://github.com/slinkp/pyproject-direnv-recipe

_PYPROJECT_RECIPE_URL="https://github.com/slinkp/pyproject-direnv-recipe"

# Resolve this file's directory even when loaded via symlink.
_pyproject_recipe_dir() {
  local src="${BASH_SOURCE[0]}"
  while [[ -L $src ]]; do
    local link
    link=$(readlink "$src")
    if [[ $link != /* ]]; then
      src="$(cd "$(dirname "$src")" && pwd)/$link"
    else
      src=$link
    fi
  done
  cd "$(dirname "$src")" && pwd
}

# Prospective venv path layout_python will use (best-effort mirror of stdlib).
_pyproject_expected_virtual_env() {
  local python=${1:-python3}
  local old_env
  old_env=$(direnv_layout_dir)/virtualenv
  if [[ -d $old_env && $python == python ]]; then
    echo "$old_env"
    return 0
  fi
  if [[ -n ${VIRTUAL_ENV:-} ]]; then
    local REPLY
    realpath.absolute "$VIRTUAL_ENV"
    echo "$REPLY"
    return 0
  fi
  local python_version
  python_version=$("$python" -c 'import platform as p; print(".".join(p.python_version_tuple()[:2]))')
  if [[ -z $python_version ]]; then
    return 1
  fi
  echo "$(direnv_layout_dir)/python-$python_version"
}

# Create dest from template if missing; warn on STDERR if skipped.
_pyproject_scaffold_file() {
  local dest=$1
  local src=$2
  if [[ -e $dest ]]; then
    echo "pyproject bootstrap: skipping existing $dest" >&2
    return 0
  fi
  mkdir -p "$(dirname "$dest")"
  cp "$src" "$dest"
  _PYPROJECT_BOOTSTRAPPED_FILES+=("$dest")
  log_status "pyproject bootstrap: created $dest"
}

_pyproject_scaffold_readme() {
  local dest=$1
  local src=$2
  if [[ -e $dest ]]; then
    echo "pyproject bootstrap: skipping existing $dest" >&2
    return 0
  fi
  local name
  name=$(basename "$PWD")
  sed "s/{{PROJECT_NAME}}/$name/g" "$src" > "$dest"
  _PYPROJECT_BOOTSTRAPPED_FILES+=("$dest")
  log_status "pyproject bootstrap: created $dest"
}

_pyproject_write_marker() {
  local marker=$1
  mkdir -p "$(dirname "$marker")"
  {
    echo "# Bootstrapped by ${_PYPROJECT_RECIPE_URL}"
    date -u +%Y-%m-%dT%H:%M:%SZ
  } > "$marker"
  log_status "pyproject bootstrap: wrote $marker"
}
_pyproject_install_githooks() {
  local hook=$PWD/githooks/pre-commit
  if [[ ! -f $hook ]]; then
    echo "pyproject bootstrap: githooks/pre-commit is missing; skip hook installation" >&2
    return 0
  fi

  chmod +x "$hook" 2>/dev/null || true
  if git config core.hooksPath githooks; then
    log_status "pyproject bootstrap: installed git hooks from githooks/"
  else
    log_error "pyproject bootstrap: failed to set git config core.hooksPath"
    return 1
  fi
}


_pyproject_scaffold() {
  local templates
  templates=$(_pyproject_recipe_dir)/templates

  _pyproject_scaffold_file "$PWD/requirements-minimal.txt" "$templates/requirements-minimal.txt"
  _pyproject_scaffold_file "$PWD/pyproject.toml" "$templates/pyproject.toml"
  _pyproject_scaffold_file "$PWD/.gitignore" "$templates/gitignore"
  _pyproject_scaffold_readme "$PWD/README.md" "$templates/project-README.md"

  mkdir -p "$PWD/scripts"
  _pyproject_scaffold_file "$PWD/scripts/freeze-requirements" "$templates/freeze-requirements"
  chmod +x "$PWD/scripts/freeze-requirements" 2>/dev/null || true
  _pyproject_scaffold_file "$PWD/scripts/lint" "$templates/lint"
  chmod +x "$PWD/scripts/lint" 2>/dev/null || true
  _pyproject_scaffold_file "$PWD/githooks/pre-commit" "$templates/pre-commit"
  chmod +x "$PWD/githooks/pre-commit" 2>/dev/null || true
}

_pyproject_bootstrap() {
  local marker pip git_initialized
  git_initialized=${1:-0}
  marker=$(direnv_layout_dir)/pyproject-bootstrapped

  if [[ -f $marker ]]; then
    return 0
  fi

  if [[ -z ${VIRTUAL_ENV:-} || ! -x $VIRTUAL_ENV/bin/pip ]]; then
    log_error "pyproject bootstrap: VIRTUAL_ENV/pip not available"
    return 1
  fi
  pip=$VIRTUAL_ENV/bin/pip

  log_status "pyproject: bootstrapping project in $PWD"
  _PYPROJECT_BOOTSTRAPPED_FILES=()
  _pyproject_scaffold

  # Always upgrade pip during bootstrap (no-op if already current).
  log_status "pyproject bootstrap: upgrading pip"
  "$pip" install --upgrade pip

  if [[ ! -f $PWD/requirements.txt ]]; then
    # Case 1: first-time project — install minimal, then freeze.
    if [[ ! -f $PWD/requirements-minimal.txt ]]; then
      echo "pyproject bootstrap: missing requirements-minimal.txt; skip install/freeze" >&2
    else
      log_status "pyproject bootstrap: pip install -r requirements-minimal.txt"
      "$pip" install -r "$PWD/requirements-minimal.txt"
      log_status "pyproject bootstrap: freezing requirements.txt"
      "$pip" freeze > "$PWD/requirements.txt"
      _PYPROJECT_BOOTSTRAPPED_FILES+=("$PWD/requirements.txt")
    fi
  else
    # Case 2: clone / existing lockfile — install lockfile, then minimal + freeze if present.
    log_status "pyproject bootstrap: pip install -r requirements.txt"
    "$pip" install -r "$PWD/requirements.txt"
    if [[ -f $PWD/requirements-minimal.txt ]]; then
      log_status "pyproject bootstrap: pip install -r requirements-minimal.txt"
      "$pip" install -r "$PWD/requirements-minimal.txt"
      log_status "pyproject bootstrap: freezing requirements.txt"
      "$pip" freeze > "$PWD/requirements.txt"
    else
      echo "pyproject bootstrap: requirements-minimal.txt missing; skip minimal install + freeze" >&2
    fi
  fi

  _pyproject_write_marker "$marker"

  if [[ $git_initialized -eq 1 ]]; then
    if git rev-parse --verify HEAD >/dev/null 2>&1; then
      echo "pyproject bootstrap: not adding bootstrapped files; Git repository already has commits" >&2
    elif ((${#_PYPROJECT_BOOTSTRAPPED_FILES[@]})); then
      git add -- "${_PYPROJECT_BOOTSTRAPPED_FILES[@]}" || return $?
      git commit -m "Initial commit" -m "Bootstrapped via direnv-python-project recipe" || return $?
    fi
  else
    echo "pyproject bootstrap: not adding bootstrapped files; Git repository already existed" >&2
  fi
  _pyproject_install_githooks || return $?
}

# Usage: layout pyproject [<python_exe>]
#
# Wraps stdlib layout_python, upgrades pip when the venv is newly created,
# adds ./scripts to PATH, and one-shot bootstraps scaffold + deps when the
# .direnv marker is absent. If the directory is not a git work tree, runs
# `git init .` before anything else.
layout_pyproject() {
  local git_initialized=0
  if ! git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    log_status "pyproject: git init ."
    git init . || return $?
    git_initialized=1
  fi

  local python=${1:-python3}
  [[ $# -gt 0 ]] && shift

  local ve_path ve_existed=0
  ve_path=$(_pyproject_expected_virtual_env "$python") || {
    log_error "pyproject: could not determine virtualenv path"
    return 1
  }
  [[ -d $ve_path ]] && ve_existed=1

  layout_python "$python" "$@" || return $?

  if [[ $ve_existed -eq 0 && -n ${VIRTUAL_ENV:-} && -d $VIRTUAL_ENV ]]; then
    log_status "pyproject: upgrading pip in $VIRTUAL_ENV"
    "$VIRTUAL_ENV/bin/pip" install --upgrade pip
  fi

  PATH_add scripts

  _pyproject_bootstrap "$git_initialized" || return $?
}
