#!/usr/bin/env bash
# Shared helpers for model-link.
set -u

MODEL_LINK_VERSION="0.1.0"

die() {
  printf 'model-link: %s\n' "$*" >&2
  exit 1
}

warn() {
  printf 'model-link: %s\n' "$*" >&2
}

expand_path() {
  local value="$1"
  case "$value" in
    "~") printf '%s\n' "$HOME" ;;
    "~/"*) printf '%s/%s\n' "$HOME" "${value#~/}" ;;
    *) printf '%s\n' "$value" ;;
  esac
}

validate_name() {
  local name="$1"
  case "$name" in
    ''|*/*|*' '*|.*|*..*) return 1 ;;
  esac
  printf '%s' "$name" | grep -Eq '^[A-Za-z0-9][A-Za-z0-9._-]*$'
}

read_config() {
  local config="$1"
  [ -f "$config" ] || die "config not found: $config"
  grep -Eq '"models"[[:space:]]*:' "$config" || die "config missing models array"
  while IFS= read -r line; do
    case "$line" in
      *'"name"'*)
        local name source target
        name="$(printf '%s\n' "$line" | sed -n 's/.*"name"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p')"
        source="$(printf '%s\n' "$line" | sed -n 's/.*"source"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p')"
        target="$(printf '%s\n' "$line" | sed -n 's/.*"target"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p')"
        [ -n "$name" ] || die "model entry missing name"
        [ -n "$source" ] || die "model $name missing source"
        [ -n "$target" ] || target="$name"
        validate_name "$name" || die "invalid model name: $name"
        validate_name "$target" || die "invalid target name: $target"
        printf '%s\t%s\t%s\n' "$name" "$source" "$target"
        ;;
    esac
  done < "$config"
}

cache_root() {
  local config="$1"
  local value
  value="$(sed -n 's/.*"cache_root"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' "$config" | head -n 1)"
  [ -n "$value" ] || value="~/.cache/model-link"
  expand_path "$value"
}

ensure_parent() {
  local path="$1"
  mkdir -p "$(dirname "$path")" || die "cannot create parent for $path"
}

link_model() {
  local name="$1" source="$2" target="$3" cache="$4" force="$5" dry_run="$6"
  local source_path target_path current
  source_path="$(expand_path "$source")"
  target_path="$cache/$target"
  [ -d "$source_path" ] || die "source directory missing for $name: $source_path"
  if [ -e "$target_path" ] || [ -L "$target_path" ]; then
    if [ -L "$target_path" ]; then
      current="$(readlink "$target_path")"
      if [ "$current" = "$source_path" ]; then
        printf 'ok %s -> %s\n' "$name" "$source_path"
        return 0
      fi
      if [ "$force" != "1" ]; then
        die "target exists for $name: $target_path -> $current"
      fi
    else
      die "target exists and is not a symlink: $target_path"
    fi
  fi
  if [ "$dry_run" = "1" ]; then
    printf 'dry-run %s -> %s\n' "$name" "$target_path"
    return 0
  fi
  ensure_parent "$target_path"
  if [ -L "$target_path" ]; then
    rm -f "$target_path" || die "cannot remove old link: $target_path"
  fi
  ln -s "$source_path" "$target_path" || die "cannot link $target_path"
  printf 'linked %s -> %s\n' "$name" "$target_path"
}

check_model() {
  local name="$1" source="$2" target="$3" cache="$4"
  local source_path target_path current
  source_path="$(expand_path "$source")"
  target_path="$cache/$target"
  [ -d "$source_path" ] || die "source directory missing for $name: $source_path"
  if [ ! -L "$target_path" ]; then
    die "missing link for $name: $target_path"
  fi
  current="$(readlink "$target_path")"
  [ "$current" = "$source_path" ] || die "wrong link for $name: $target_path -> $current"
  printf 'ok %s -> %s\n' "$name" "$source_path"
}

list_model() {
  printf '%s\t%s\t%s\n' "$1" "$2" "$3"
}
