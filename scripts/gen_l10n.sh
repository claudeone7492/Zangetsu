#!/usr/bin/env bash
# The entry point for regenerating the Dart localizations. Use this instead of
# calling `flutter gen-l10n` directly.
#
# `flutter gen-l10n` owns lib/l10n/app_localizations.dart and, on current
# Flutter, writes the delegates as a single spread:
#
#     delegate,
#     ...GlobalMaterialLocalizations.delegates,
#
# The app needs the three delegates spelled out — the Cupertino pickers and the
# Localizations widgets the TV screens use resolve through them — so this
# script regenerates and then puts the explicit list back. Without it every
# generation leaves a hand-fix behind, and the fix is silently lost the next
# time someone runs the generator.
#
#   scripts/gen_l10n.sh                 # regenerate + restore, the normal call
#   scripts/gen_l10n.sh --no-nullable-getter   # extra flags go to flutter
#
# `flutter pub get` regenerates the file too, because pubspec.yaml sets
# `generate: true` and pub get drives codegen — so a plain `pub get`, with no
# l10n work in sight, reverts the block on its own. That revert did land twice
# in this port. Run `scripts/gen_l10n.sh` (or at least
# `scripts/check_l10n_delegates.sh`) after a pub get, and when the analyzer
# suddenly reports thousands of errors right after a generation, re-run
# `flutter pub get` and then the analyzer before believing the count: stale
# package resolution produces phantom errors that look like your own breakage.
#
# Exit codes: 0 when the delegates are explicit afterwards, 1 when the
# generator failed, 2 when app_localizations.dart no longer has a shape this
# script recognises (the selector moved upstream — fix the script, not the
# generated file).
set -uo pipefail

cd "$(dirname "$0")/.." || exit 1

# The persistent toolchain lives on /workspace and is put on PATH by env.sh.
if ! command -v flutter >/dev/null 2>&1 && [ -f scripts/env.sh ]; then
  # shellcheck source=/dev/null
  . scripts/env.sh
fi
if ! command -v flutter >/dev/null 2>&1; then
  echo "gen_l10n.sh: flutter is not on PATH and scripts/env.sh did not provide it" >&2
  exit 1
fi

flutter gen-l10n "$@" || exit 1

python3 - <<'PY'
import sys
from pathlib import Path

PATH = Path('lib/l10n/app_localizations.dart')
DOC_SPREAD = '  /// GlobalMaterialLocalizations.delegates.\n'
DOC_EXPLICIT = (
    '  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,\n'
    '  /// and GlobalWidgetsLocalizations.delegate.\n'
)
LIST_SPREAD = '        delegate,\n        ...GlobalMaterialLocalizations.delegates,\n'
LIST_EXPLICIT = (
    '        delegate,\n'
    '        GlobalMaterialLocalizations.delegate,\n'
    '        GlobalCupertinoLocalizations.delegate,\n'
    '        GlobalWidgetsLocalizations.delegate,\n'
)
HINT = (
    'lib/l10n/app_localizations.dart no longer matches the shape gen_l10n.sh '
    'expects. Compare it with the committed version and teach the script the '
    'new selector; do not hand-edit the generated file.'
)

text = PATH.read_text(encoding='utf-8')
found = {DOC_SPREAD: DOC_SPREAD in text, LIST_SPREAD: LIST_SPREAD in text}
explicit = DOC_EXPLICIT in text and LIST_EXPLICIT in text

if explicit and not any(found.values()):
    print('gen_l10n.sh: delegates already explicit')
    sys.exit(0)
if not all(found.values()):
    print(HINT, file=sys.stderr)
    sys.exit(2)

text = text.replace(DOC_SPREAD, DOC_EXPLICIT).replace(LIST_SPREAD, LIST_EXPLICIT)
if DOC_EXPLICIT not in text or LIST_EXPLICIT not in text:
    print(HINT, file=sys.stderr)
    sys.exit(2)
PATH.write_text(text, encoding='utf-8')
print('gen_l10n.sh: restored the explicit delegates in', PATH)
PY

# The restore above is the fix; this is the assertion that it worked, and the
# same check CI runs on its own.
bash scripts/check_l10n_delegates.sh
