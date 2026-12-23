#!/usr/bin/env bash
# Code-signs Windows programs (Authenticode) so that Smart App Control and
# SmartScreen see a verified publisher instead of "Unknown publisher".
#
#   tools/release/sign_windows.sh "path/to/A Bridge Too Far.exe" [more files...]
#
# package_windows.sh calls this by itself when signing is set up; you only
# run it by hand to sign or re-check a file. It works on Linux (no Windows
# tools needed): it uses Jsign (https://ebourg.github.io/jsign), which it
# downloads once into ~/.cache/abtf/ and checks against a pinned SHA-256.
# Needs Java 8 or later and curl.
#
# Settings come from the environment, or from tools/release/signing.env
# (kept out of git; copy signing.env.example and fill it in). See
# docs/CODE_SIGNING.md for setting up the certificate.
#
# Azure Artifact Signing (formerly Azure Trusted Signing), the normal way:
#   ABTF_SIGN_ENDPOINT   e.g. https://eus.codesigning.azure.net (your account's region)
#   ABTF_SIGN_ACCOUNT    the Artifact Signing account name
#   ABTF_SIGN_PROFILE    the certificate profile name
#   and either a service principal (an app registration with the
#   "Artifact Signing Certificate Profile Signer" role,
#   called "Trusted Signing Certificate Profile Signer" in older portals):
#     AZURE_TENANT_ID, AZURE_CLIENT_ID, AZURE_CLIENT_SECRET
#   or nothing more, if you are signed in with the Azure CLI ("az login");
#   the script then asks az for a token.
#
# A .pfx file, for testing the pipeline with a self-signed certificate
# (Windows will NOT trust that; it only proves the step works):
#   ABTF_SIGN_PFX, ABTF_SIGN_PFX_PASSWORD
#
# Exit status: 0 signed and checked; 1 failed; 3 signing is not set up.

set -euo pipefail
ROOT="$(cd "$(dirname "$(readlink -f "$0")")/../.." && pwd)"

JSIGN_VERSION="7.6"
JSIGN_SHA256="6cf58aa080e7ff82656f320cff8d4a3bff30408df8766806dcba3740dd839fa5"
JSIGN_URL="https://github.com/ebourg/jsign/releases/download/$JSIGN_VERSION/jsign-$JSIGN_VERSION.jar"
APP_NAME="A Bridge Too Far: River Assault"

[ $# -ge 1 ] || { echo "usage: $0 FILE.exe [FILE...]" >&2; exit 1; }
for f in "$@"; do
	[ -s "$f" ] || { echo "sign_windows.sh: no such file: $f" >&2; exit 1; }
done

if [ -f "$ROOT/tools/release/signing.env" ]; then
	# shellcheck disable=SC1091
	set -a; . "$ROOT/tools/release/signing.env"; set +a
fi

mode=""
if [ -n "${ABTF_SIGN_ENDPOINT:-}${ABTF_SIGN_ACCOUNT:-}${ABTF_SIGN_PROFILE:-}" ]; then
	mode=azure
	for v in ABTF_SIGN_ENDPOINT ABTF_SIGN_ACCOUNT ABTF_SIGN_PROFILE; do
		[ -n "${!v:-}" ] || { echo "sign_windows.sh: $v is not set" >&2; exit 1; }
	done
elif [ -n "${ABTF_SIGN_PFX:-}" ]; then
	mode=pfx
	[ -f "$ABTF_SIGN_PFX" ] || { echo "sign_windows.sh: no such file: $ABTF_SIGN_PFX" >&2; exit 1; }
else
	echo "sign_windows.sh: signing is not set up (see docs/CODE_SIGNING.md)" >&2
	exit 3
fi

command -v java >/dev/null || { echo "sign_windows.sh: Java is needed (e.g. sudo apt install default-jre-headless)" >&2; exit 1; }

# Jsign, downloaded once and checked.
cache="${XDG_CACHE_HOME:-$HOME/.cache}/abtf"
jar="$cache/jsign-$JSIGN_VERSION.jar"
if ! echo "$JSIGN_SHA256  $jar" | sha256sum -c --status 2>/dev/null; then
	mkdir -p "$cache"
	echo "Downloading Jsign $JSIGN_VERSION"
	curl -fsSL -o "$jar.part" "$JSIGN_URL"
	if ! echo "$JSIGN_SHA256  $jar.part" | sha256sum -c --status; then
		rm -f "$jar.part"
		echo "sign_windows.sh: the Jsign download does not match its pinned SHA-256" >&2
		exit 1
	fi
	mv "$jar.part" "$jar"
fi
jsign() { java -jar "$jar" "$@" 2> >(grep -v '^Picked up ' >&2); }

if [ "$mode" = azure ]; then
	endpoint="${ABTF_SIGN_ENDPOINT#https://}"; endpoint="${endpoint%/}"
	args=(--storetype TRUSTEDSIGNING --keystore "$endpoint"
		--alias "$ABTF_SIGN_ACCOUNT/$ABTF_SIGN_PROFILE")
	if [ -z "${AZURE_TENANT_ID:-}" ] || [ -z "${AZURE_CLIENT_ID:-}" ] || [ -z "${AZURE_CLIENT_SECRET:-}" ]; then
		command -v az >/dev/null || {
			echo "sign_windows.sh: set AZURE_TENANT_ID, AZURE_CLIENT_ID and AZURE_CLIENT_SECRET," >&2
			echo "or install the Azure CLI and run \"az login\"" >&2
			exit 1; }
		token="$(az account get-access-token --resource https://codesigning.azure.net \
			--query accessToken -o tsv)"
		args+=(--storepass "$token")
	fi
	# Jsign timestamps Artifact Signing signatures by itself (the
	# certificate lasts 3 days; the timestamp keeps the signature valid).
	echo "Signing with Azure Artifact Signing ($ABTF_SIGN_ACCOUNT/$ABTF_SIGN_PROFILE)"
else
	alias="${ABTF_SIGN_PFX_ALIAS:-}"
	args=(--storetype PKCS12 --keystore "$ABTF_SIGN_PFX" --storepass "${ABTF_SIGN_PFX_PASSWORD:-}")
	[ -n "$alias" ] && args+=(--alias "$alias")
	[ -n "${ABTF_SIGN_TSA:-}" ] && args+=(--tsaurl "$ABTF_SIGN_TSA")
	echo "Signing with $ABTF_SIGN_PFX (test certificate: Windows will not trust it)"
fi

# One run for all files: Artifact Signing counts each certificate fetch.
jsign "${args[@]}" --alg SHA-256 --name "$APP_NAME" --replace "$@"

# Check each file: read the signature back and show who signed it.
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
for f in "$@"; do
	cp "$f" "$tmp/check.exe"
	if ! jsign extract --format DER "$tmp/check.exe" >/dev/null 2>&1 || [ ! -s "$tmp/check.exe.sig" ]; then
		echo "sign_windows.sh: $f has no signature after signing" >&2
		exit 1
	fi
	signer="$(openssl pkcs7 -inform DER -in "$tmp/check.exe.sig" -print_certs -noout 2>/dev/null \
		| sed -n 's/^subject=//p' | head -1)"
	echo "Signed: $(basename "$f")${signer:+  ($signer)}"
	rm -f "$tmp/check.exe" "$tmp/check.exe.sig"
done
