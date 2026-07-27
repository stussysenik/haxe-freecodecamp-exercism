#!/bin/sh
# The gate. Must exit 0 before any handoff or completion claim.
#
#   ./verify.sh            all gates
#   ./verify.sh --quick    skip the test suite (edit loop)
#
# Gates: shared-source · openspec · purity · tests · monochrome · secrets
set -u
cd "$(dirname "$0")" || exit 1

QUICK=0
for arg in "$@"; do
  case "$arg" in
    --quick) QUICK=1 ;;
    -h|--help) sed -n '2,8p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "Unknown option: $arg" >&2; exit 2 ;;
  esac
done

FAILED=0
pass() { printf '  ok    %s\n' "$1"; }
fail() { printf '  FAIL  %s\n' "$1"; FAILED=1; }
skip() { printf '  skip  %s\n' "$1"; }

# --- shared-source: one contract, no per-agent drift ------------------------
printf 'shared-source\n'
for f in CODEX.md GEMINI.md; do
  if [ ! -L "$f" ]; then
    fail "$f is not a symlink to CLAUDE.md"
  elif [ "$(readlink "$f")" != "CLAUDE.md" ]; then
    fail "$f points at $(readlink "$f"), not CLAUDE.md"
  else
    pass "$f -> CLAUDE.md"
  fi
done
for f in SPEC.md CONTEXT.md IDEA.md; do
  [ -f "$f" ] && pass "$f present" || fail "$f missing"
done

# --- openspec: active changes validate strictly -----------------------------
printf 'openspec\n'
if ! command -v openspec >/dev/null 2>&1; then
  skip 'openspec CLI not installed'
elif [ ! -d openspec/changes ]; then
  skip 'no openspec/changes'
else
  found=0
  for d in openspec/changes/*/; do
    [ -d "$d" ] || continue
    name=$(basename "$d")
    [ "$name" = "archive" ] && continue
    found=1
    if openspec validate "$name" --strict >/tmp/ospec.$$ 2>&1; then
      pass "$name --strict"
    else
      fail "$name --strict"
      sed 's/^/        /' /tmp/ospec.$$
    fi
    rm -f /tmp/ospec.$$
  done
  [ "$found" -eq 0 ] && skip 'no active changes'
fi

# --- purity: core and gen stay target-agnostic ------------------------------
printf 'purity\n'
if [ ! -d src/core ] && [ ! -d src/gen ]; then
  skip 'src/core and src/gen not scaffolded yet'
else
  hits=$(grep -rnE '^[[:space:]]*(import|using)[[:space:]]+(js\.|sys\.|haxe\.io\.Bytes\.Browser)|Browser\.' \
         src/core src/gen 2>/dev/null)
  if [ -n "$hits" ]; then
    fail 'platform imports found in pure core'
    printf '%s\n' "$hits" | sed 's/^/        /'
  else
    pass 'no js./sys. imports under src/core, src/gen'
  fi
fi

# --- tests: cheap, pure, no browser -----------------------------------------
printf 'tests\n'
if [ "$QUICK" -eq 1 ]; then
  skip 'tests (--quick)'
elif [ ! -f test.hxml ]; then
  skip 'test.hxml not scaffolded yet'
elif haxe test.hxml >/tmp/htest.$$ 2>&1; then
  pass 'haxe test.hxml'
  rm -f /tmp/htest.$$
else
  fail 'haxe test.hxml'
  tail -30 /tmp/htest.$$ | sed 's/^/        /'
  rm -f /tmp/htest.$$
fi

# --- monochrome: zero chromatic color values --------------------------------
printf 'monochrome\n'
STYLES=$(find public -type f \( -name '*.css' -o -name '*.html' \) 2>/dev/null)
if [ -z "$STYLES" ]; then
  skip 'no stylesheets yet'
else
  chromatic=$(
    # hex literals whose channels are not all equal
    grep -ohE '#[0-9a-fA-F]{3,8}\b' $STYLES 2>/dev/null | awk '
      { v = tolower(substr($0, 2)); n = length(v)
        if (n == 3 || n == 4) { r = substr(v,1,1); g = substr(v,2,1); b = substr(v,3,1) }
        else if (n == 6 || n == 8) { r = substr(v,1,2); g = substr(v,3,2); b = substr(v,5,2) }
        else next
        if (r != g || g != b) print "#" v }'
    # rgb()/rgba() with unequal channels
    grep -ohE 'rgba?\([^)]*\)' $STYLES 2>/dev/null | awk '
      { s = $0; gsub(/[^0-9., ]/, " ", s); n = split(s, p, /[ ,]+/)
        c = 0; for (i = 1; i <= n; i++) if (p[i] != "") { c++; v[c] = p[i] + 0 }
        if (c >= 3 && (v[1] != v[2] || v[2] != v[3])) print $0 }'
    # hsl()/hsla() with non-zero saturation
    grep -ohE 'hsla?\([^)]*\)' $STYLES 2>/dev/null | awk '
      { s = $0; gsub(/[^0-9.% ,]/, " ", s); n = split(s, p, /[ ,]+/)
        c = 0; for (i = 1; i <= n; i++) if (p[i] != "") { c++; v[c] = p[i] + 0 }
        if (c >= 2 && v[2] != 0) print $0 }'
    # oklch()/lch()/lab()/oklab() with non-zero chroma
    grep -ohE 'ok?l(ch|ab)\([^)]*\)' $STYLES 2>/dev/null | awk '
      { s = $0; gsub(/[^0-9.% ]/, " ", s); n = split(s, p, /[ ]+/)
        c = 0; for (i = 1; i <= n; i++) if (p[i] != "") { c++; v[c] = p[i] + 0 }
        if (c >= 2 && v[2] != 0) print $0 }'
    # named hues
    grep -ohiE '\b(red|green|blue|yellow|orange|purple|pink|brown|cyan|magenta|teal|olive|navy|maroon|lime|aqua|fuchsia|silver|gold|coral|salmon|indigo|violet|crimson|tomato|khaki|plum|orchid|tan|beige|ivory|azure|lavender)\b' \
      $STYLES 2>/dev/null
  )
  if [ -n "$chromatic" ]; then
    fail 'chromatic color values in stylesheet (design is monochrome)'
    printf '%s\n' "$chromatic" | sort -u | sed 's/^/        /'
  else
    pass 'zero chromatic color values'
  fi
fi

# --- secrets: the Cerebras key never lands in git ---------------------------
printf 'secrets\n'
if git rev-parse --git-dir >/dev/null 2>&1; then
  if git ls-files --error-unmatch .env.local >/dev/null 2>&1; then
    fail '.env.local is tracked by git'
  else
    pass '.env.local not tracked'
  fi
  leaked=$(git ls-files -z 2>/dev/null | xargs -0 grep -lE 'csk-[A-Za-z0-9]{16,}' 2>/dev/null)
  if [ -n "$leaked" ]; then
    fail 'Cerebras-shaped key in tracked files'
    printf '%s\n' "$leaked" | sed 's/^/        /'
  else
    pass 'no key material in tracked files'
  fi
else
  skip 'not a git repository'
fi

printf '\n'
if [ "$FAILED" -eq 0 ]; then
  [ "$QUICK" -eq 1 ] && echo 'ALL GATES PASSED (quick — tests not run)' || echo 'ALL GATES PASSED'
  exit 0
fi
echo 'SOME GATES FAILED'
exit 1
