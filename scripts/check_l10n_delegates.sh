#!/usr/bin/env bash
# Fails when lib/l10n/app_localizations.dart has gone back to the spread form:
#
#     delegate,
#     ...GlobalMaterialLocalizations.delegates,
#
# The app needs the three delegates spelled out, and the generator replaces
# them with the spread every time it runs — including on `flutter pub get`,
# because pubspec.yaml sets `generate: true` and pub get drives codegen. That
# makes the revert easy to commit by accident: nothing fails, the app still
# builds, and the missing delegates only show up as untranslated Cupertino
# widgets and Localizations lookups at runtime.
#
# Call it after anything that regenerates the catalogue:
#
#   scripts/check_l10n_delegates.sh      # exit 1 on the spread form
#
# scripts/gen_l10n.sh runs it for you; CI can run it on its own.
set -uo pipefail

cd "$(dirname "$0")/.." || exit 1

FILE=lib/l10n/app_localizations.dart
if [ ! -f "$FILE" ]; then
  echo "check_l10n_delegates.sh: $FILE is missing" >&2
  exit 1
fi

if grep -qF '...GlobalMaterialLocalizations.delegates,' "$FILE"; then
  echo "check_l10n_delegates.sh: $FILE lists the delegates as a spread." >&2
  echo "  The generator rewrote it — that is what flutter gen-l10n and" >&2
  echo "  flutter pub get do. Restore the explicit list with" >&2
  echo "  scripts/gen_l10n.sh, and re-run the build after it." >&2
  exit 1
fi

for delegate in GlobalMaterialLocalizations GlobalCupertinoLocalizations GlobalWidgetsLocalizations; do
  if ! grep -qF "        $delegate.delegate," "$FILE"; then
    echo "check_l10n_delegates.sh: $delegate.delegate is not listed in $FILE" >&2
    echo "  Expected the three delegates spelled out; see scripts/gen_l10n.sh." >&2
    exit 1
  fi
done

echo "check_l10n_delegates.sh: delegates ok"
