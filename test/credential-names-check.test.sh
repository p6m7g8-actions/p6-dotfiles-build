#!/bin/sh
# Tests for bin/credential-names-check.sh. Builds throwaway git repos and checks
# output and exit codes. Run with any POSIX sh:  sh test/credential-names-check.test.sh
# The shell used to run the script under test can be set with CHECK_SH (default sh).

here=$(cd "$(dirname "$0")" && pwd)
script=$here/../bin/credential-names-check.sh
check_sh=${CHECK_SH:-sh}

tmp=$(mktemp -d) || exit 2
trap 'rm -rf "$tmp"' EXIT HUP INT TERM

pass=0
fail=0

# new_repo <name>: fresh git repo in $tmp/<name>, left as the current directory.
new_repo() {
  mkdir "$tmp/$1" && cd "$tmp/$1" || exit 2
  git init -q .
}

# run <mode>: runs the script here, output in $out, exit code in $rc.
run() {
  out=$($check_sh "$script" "$1" 2>&1)
  rc=$?
}

ok() {
  pass=$((pass + 1))
  echo "ok   - $1"
}

nok() {
  fail=$((fail + 1))
  echo "FAIL - $1"
  echo "       rc=$rc"
  echo "$out" | sed 's/^/       | /'
}

expect_rc() { # <name> <rc>
  if [ "$rc" -eq "$2" ]; then ok "$1 (exit $2)"; else nok "$1 (want exit $2)"; fi
}

expect_has() { # <name> <fixed string>
  case $out in
  *"$2"*) ok "$1" ;;
  *) nok "$1 (missing: $2)" ;;
  esac
}

expect_lacks() { # <name> <fixed string>
  case $out in
  *"$2"*) nok "$1 (unexpected: $2)" ;;
  *) ok "$1" ;;
  esac
}

# 1. No allow file: behavior unchanged.
new_repo noallow
mkdir tmpl && echo x >tmpl/auth.json
run warn
expect_rc "no allow file, warn" 0
expect_has "no allow file, warn flags the hit" "::warning file=tmpl/auth.json::"
run enforce
expect_rc "no allow file, enforce" 1
expect_has "no allow file, enforce flags the hit" "::error file=tmpl/auth.json::"

# 2. Valid entry suppresses the hit in warn and enforce.
new_repo exact
mkdir tmpl && echo x >tmpl/auth.json
echo 'tmpl/auth.json  # template with placeholder values, no real credentials' >.credential-check-allow
run warn
expect_rc "exact entry, warn" 0
expect_lacks "exact entry, warn: not counted" "::warning file=tmpl/auth.json"
expect_has "exact entry, warn: notice with reason" "::notice file=tmpl/auth.json::Allowed by .credential-check-allow"
expect_has "exact entry, warn: reason printed" "template with placeholder values, no real credentials"
run enforce
expect_rc "exact entry, enforce" 0
expect_lacks "exact entry, enforce: not an error" "::error"

# 3. Glob entry.
new_repo glob
mkdir -p tmpl/a/b && echo x >tmpl/a/auth.json && echo x >tmpl/a/b/id_rsa && echo x >other.pem
printf 'tmpl/*  # templates only\n' >.credential-check-allow
run enforce
expect_rc "glob entry, enforce (other.pem still hits)" 1
expect_has "glob entry covers nested path 1" "::notice file=tmpl/a/auth.json::"
expect_has "glob entry covers nested path 2" "::notice file=tmpl/a/b/id_rsa::"
expect_has "glob entry leaves other.pem counted" "::error file=other.pem::"

# 4. Entry without a reason is malformed and ignored.
new_repo noreason
echo x >auth.json
printf 'auth.json\n' >.credential-check-allow
run warn
expect_rc "no reason, warn" 0
expect_has "no reason, warn: names file and line" "::warning file=.credential-check-allow,line=1::"
expect_has "no reason, warn: hit still counted" "::warning file=auth.json::"
run enforce
expect_rc "no reason, enforce" 1
expect_has "no reason, enforce: names file and line" "::error file=.credential-check-allow,line=1::"

# 4b. Empty reason is malformed too; malformed entry alone fails enforce.
new_repo emptyreason
echo x >README
printf '# header\n\nauth.json  #   \n' >.credential-check-allow
run warn
expect_rc "empty reason, warn" 0
expect_has "empty reason, warn: line number" "line=3"
run enforce
expect_rc "empty reason, enforce fails with no hits" 1

# 5. Comment and blank lines are ignored.
new_repo comments
echo x >README
printf '# a comment\n\n   \n   # indented comment\n\t\n' >.credential-check-allow
run enforce
expect_rc "comments and blanks only, enforce" 0
expect_lacks "comments and blanks only: no malformed report" "Malformed"
expect_has "comments and blanks only: clean" "no credential-like file names found"

# 6. A hit not covered by the allow file still counts; valid entries around it work.
new_repo partial
mkdir tmpl && echo x >tmpl/auth.json && echo x >credentials.json
printf '# reviewed\ntmpl/auth.json  # placeholder template\n' >.credential-check-allow
run enforce
expect_rc "partial coverage, enforce" 1
expect_has "partial coverage: uncovered hit is an error" "::error file=credentials.json::"
expect_lacks "partial coverage: covered hit is not" "::error file=tmpl/auth.json"
expect_has "partial coverage: summary counts" "1 credential-like file name(s) found, 1 allowed, 0 malformed"

# 7. Off mode does nothing, even with a malformed allow file.
new_repo off
echo x >auth.json
printf 'auth.json\n' >.credential-check-allow
run off
expect_rc "off mode" 0
expect_lacks "off mode prints no annotations" "::"

# 8. File contents are never printed; CRLF allow files work.
new_repo crlf
echo SECRET-CONTENT-123 >auth.json
printf 'auth.json  # crlf reason\r\n' >.credential-check-allow
run enforce
expect_rc "CRLF allow file, enforce" 0
expect_lacks "contents never printed" "SECRET-CONTENT-123"

echo "passed=$pass failed=$fail"
[ "$fail" -eq 0 ]
