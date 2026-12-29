#!/usr/bin/env bash
set -euo pipefail

# Shallow-fetches a public OpenBackbone repository at a validated git ref.
# Usage: clone-repo.sh <repo-name> <ref> <dest-dir> [--full-tags]

if [ "$#" -lt 3 ] || [ "$#" -gt 4 ]; then
  echo "usage: $0 <repo-name> <ref> <dest-dir> [--full-tags]" >&2
  exit 2
fi

repo_name="$1"
git_ref="$2"
dest_dir="$3"
full_tags="${4:-}"

if [[ ! "$repo_name" =~ ^[a-z0-9][a-z0-9-]*$ ]]; then
  echo "error: invalid repo name: ${repo_name}" >&2
  exit 2
fi
if [ -z "$git_ref" ]; then
  git_ref="main"
fi
if [[ ! "$git_ref" =~ ^[A-Za-z0-9._/-]+$ ]] || [[ "$git_ref" == -* ]] || [[ "$git_ref" == *".."* ]]; then
  echo "error: invalid git ref: ${git_ref}" >&2
  exit 2
fi
if [ -n "$full_tags" ] && [ "$full_tags" != "--full-tags" ]; then
  echo "error: unknown option: ${full_tags}" >&2
  exit 2
fi
if [ -z "$dest_dir" ] || [[ "$dest_dir" == -* ]]; then
  echo "error: invalid destination directory: ${dest_dir}" >&2
  exit 2
fi
if [ -e "$dest_dir" ]; then
  echo "error: destination already exists: ${dest_dir}" >&2
  exit 2
fi

git init -q -- "$dest_dir"
git -C "$dest_dir" remote add -- origin "https://github.com/OpenBackbone/${repo_name}.git"

if [ "$full_tags" = "--full-tags" ]; then
  git -C "$dest_dir" fetch -q --tags -- origin "$git_ref"
else
  git -C "$dest_dir" fetch -q --depth 1 -- origin "$git_ref"
fi
git -C "$dest_dir" checkout -q --detach FETCH_HEAD
echo "Checked out OpenBackbone/${repo_name} @ $(git -C "$dest_dir" rev-parse --short HEAD) (ref ${git_ref})"
