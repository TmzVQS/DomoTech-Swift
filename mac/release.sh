#!/usr/bin/env bash
# Publie DomoTech-Swift : étiquette vX.Y.Z, appli signée et version.json (lu par les applis installées).
#   mac/release.sh 2.0.1 "Notes"
# Le fichier est signé (Ed25519) avec mac/signature-maj.cle : les applis installées refusent une mise à jour sans cette
# signature. Perdre cette clé oblige à retélécharger l'appli à la main ; elle ne doit jamais aller sur GitHub.
set -euo pipefail
cd "$(dirname "$0")/.."
VERSION="${1:-}"; NOTES="${2:-}"
[[ "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "Usage : $0 <version x.y.z> [notes]" >&2; exit 1; }
[[ "$(git branch --show-current)" = main ]] || { echo "À lancer sur la branche main." >&2; exit 1; }
[[ -f mac/signature-maj.cle ]] || { echo "mac/signature-maj.cle manquant : impossible de signer." >&2; exit 1; }
[[ -z "$(git status --porcelain)" ]] || { echo "Des modifications ne sont pas commitées." >&2; exit 1; }
[[ "$(git config user.email)" == *@users.noreply.github.com ]] || { echo "user.email n'est pas une adresse noreply." >&2; exit 1; }
TAG="v$VERSION"
git rev-parse "$TAG" >/dev/null 2>&1 && { echo "$TAG existe déjà." >&2; exit 1; }
export PATH="/opt/homebrew/opt/rustup/bin:$PATH"

sed -i '' -E "1,/^version = /s/^version = \".*\"/version = \"$VERSION\"/" mac/moteur/Cargo.toml
(cd bureau && cargo test --quiet)
(cd mac/moteur && CARGO_TARGET_DIR="$PWD/../build/cargo" cargo test --quiet)
mac/build.sh release
(cd bureau && cargo run --quiet --example signe -- ../mac/signature-maj.cle "$VERSION" ../mac/dist/DomoTech-Swift.zip)
# Rien des essais ni de ce Mac dans l'appli publiée
if strings mac/dist/DomoTech.app/Contents/MacOS/DomoTech | grep -E "ENTREPOT_|/Users/$USER"; then echo "Traces d'essai ou chemins de ce Mac dans l'appli." >&2; exit 1; fi

if ! git diff --quiet; then git add mac/moteur/Cargo.toml mac/moteur/Cargo.lock; git commit --quiet -m "DomoTech-Swift $VERSION"; fi
AUTRES="$(git log --format='%ae%n%ce' | sort -u | grep -v '@users.noreply.github.com' || true)"
[[ -z "$AUTRES" ]] || { echo "Un commit contient une adresse non-noreply." >&2; exit 1; }
git tag -a "$TAG" -m "DomoTech-Swift $VERSION"
git push --quiet origin main "$TAG"
# Les applis installées lisent ce fichier dans la dernière version (« latest »)
python3 -c 'import json,sys; json.dump({"version": sys.argv[1], "notes": sys.argv[2]}, open("mac/dist/version.json", "w"), ensure_ascii=False)' "$VERSION" "$NOTES"
gh release create "$TAG" --repo TmzVQS/DomoTech-Swift --latest --title "DomoTech-Swift $VERSION" --notes "$NOTES" mac/dist/DomoTech-Swift.zip mac/dist/DomoTech-Swift.zip.sig mac/dist/version.json
