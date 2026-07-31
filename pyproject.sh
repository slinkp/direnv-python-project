# direnv lib: layout pyproject
# Symlink into ~/.config/direnv/lib/pyproject.sh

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

# Usage: layout pyproject [<python_exe>]
#
# Wraps stdlib layout_python, upgrades pip when the venv is newly created,
# and adds ./scripts to PATH.
layout_pyproject() {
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
}
