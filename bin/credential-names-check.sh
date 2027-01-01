#!/bin/sh
# Flag credential-like file NAMES in the current git repo. Prints paths only,
# never file contents.
#
# Usage: credential-names-check.sh [warn|enforce|off]   (default: warn)
#   warn     print ::warning annotations, exit 0
#   enforce  print ::error annotations, exit 1 when anything matches
#   off      do nothing, exit 0
#
# Checked: tracked files (git ls-files) plus untracked, non-ignored files
# (git ls-files --others --exclude-standard) of the repo in the current
# directory. Nested git repos (for example cloned dependencies) are listed by
# git as a single "dir/" entry and are never descended into.
#
# Allow file: an optional .credential-check-allow at the root of the checked
# repo (the current directory) accepts reviewed hits. One entry per line:
#   <path glob>  # <reason>
# The glob is matched with a shell `case` against the full repo-relative path
# (so `*` also spans `/`). The reason after `#` is required. Blank lines and
# lines that start with `#` are ignored. A malformed entry (no reason, or an
# empty reason) is reported, ignored, and makes enforce mode exit 1.

set -f

mode=${1:-${CREDENTIAL_CHECK:-warn}}

case $mode in
off)
  echo "credential-names-check: mode=off, skipping"
  exit 0
  ;;
warn | enforce) ;;
*)
  echo "::error::credential-names-check: unknown mode '$mode' (use warn, enforce or off)"
  exit 2
  ;;
esac

# Prints "<pattern>" for the first pattern that matches path $1, else nothing.
match_pattern() {
  p=$1
  base=${p##*/}
  case $base in
  credentials*) echo "credentials*" ;;
  *.tfrc.json) echo "*.tfrc.json" ;;
  auth.json) echo "auth.json" ;;
  oauth_creds.json) echo "oauth_creds.json" ;;
  id_*) echo "id_*" ;;
  *.pem) echo "*.pem" ;;
  .npmrc) echo ".npmrc" ;;
  *)
    case /$p in
    */cli/cache/*) echo "cli/cache/" ;;
    esac
    ;;
  esac
}

allow_file=.credential-check-allow
cr=$(printf '\r')

# Strips leading and trailing whitespace from $1 into $trimmed.
trim() {
  trimmed=${1#"${1%%[![:space:]]*}"}
  trimmed=${trimmed%"${trimmed##*[![:space:]]}"}
}

# Parses one allow file line $1 into $a_state (skip, bad or ok), $a_glob and
# $a_reason.
parse_allow_line() {
  a_glob=
  a_reason=
  trim "$1"
  case $trimmed in
  '' | '#'*)
    a_state=skip
    return
    ;;
  esac
  case $trimmed in
  *'#'*)
    trim "${trimmed%%#*}"
    a_glob=$trimmed
    trim "${1#*#}"
    a_reason=$trimmed
    ;;
  esac
  if [ -n "$a_glob" ] && [ -n "$a_reason" ]; then
    a_state=ok
  else
    a_state=bad
  fi
}

# Prints the reason when path $1 matches a valid allow entry, else nothing.
allow_reason() {
  [ -f "$allow_file" ] || return 0
  while IFS= read -r line || [ -n "$line" ]; do
    parse_allow_line "${line%"$cr"}"
    [ "$a_state" = ok ] || continue
    # shellcheck disable=SC2254 # the glob from the allow file is the point
    case $1 in
    $a_glob)
      printf '%s\n' "$a_reason"
      return 0
      ;;
    esac
  done <"$allow_file"
}

list=$(
  {
    git -c core.quotepath=off ls-files
    git -c core.quotepath=off ls-files --others --exclude-standard
  } | sort -u
) || {
  echo "::error::credential-names-check: not a git repository"
  exit 2
}

if [ "$mode" = "enforce" ]; then
  level=error
else
  level=warning
fi

# Report malformed allow entries once, up front.
bad=0
if [ -f "$allow_file" ]; then
  n=0
  while IFS= read -r line || [ -n "$line" ]; do
    n=$((n + 1))
    parse_allow_line "${line%"$cr"}"
    [ "$a_state" = bad ] || continue
    bad=$((bad + 1))
    echo "::$level file=$allow_file,line=$n::Malformed entry in $allow_file line $n (expected '<path glob>  # <reason>', reason required). Entry ignored."
  done <"$allow_file"
fi

count=0
allowed=0
# Split on newlines only so paths with spaces survive.
oldifs=$IFS
IFS='
'
for f in $list; do
  pat=$(match_pattern "$f")
  [ -n "$pat" ] || continue
  reason=$(allow_reason "$f")
  if [ -n "$reason" ]; then
    allowed=$((allowed + 1))
    echo "::notice file=$f::Allowed by $allow_file (matches $pat): $reason"
    continue
  fi
  count=$((count + 1))
  echo "::$level file=$f::Credential-like file name (matches $pat). Remove it from the repo or add it to .gitignore."
done
IFS=$oldifs

if [ "$count" -eq 0 ] && [ "$bad" -eq 0 ]; then
  echo "credential-names-check: no credential-like file names found ($allowed allowed by $allow_file)"
  exit 0
fi

echo "credential-names-check: $count credential-like file name(s) found, $allowed allowed, $bad malformed allow entr(ies) (mode=$mode)"
if [ "$mode" = "enforce" ]; then
  exit 1
fi
exit 0
