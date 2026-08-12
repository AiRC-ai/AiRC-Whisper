#!/usr/bin/env bash
set -Eeuo pipefail

# Keep the app's bundled model reproducible. The repository revision and
# checksum come from the Hugging Face LFS metadata for ggml-base.en.bin.
MODEL_REPOSITORY="ggerganov/whisper.cpp"
MODEL_REVISION="5359861c739e955e79d9a303bcbc70fb988958b1"
MODEL_FILENAME="ggml-base.en.bin"
MODEL_SHA256="a03779c86df3323075f5e796cb2ce5029f00ec8869eee3fdfb897afe36c6d002"
MODEL_URL="https://huggingface.co/${MODEL_REPOSITORY}/resolve/${MODEL_REVISION}/${MODEL_FILENAME}"

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPOSITORY_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
DESTINATION="${1:-$REPOSITORY_ROOT/models/$MODEL_FILENAME}"

sha256_file() {
  if command -v shasum >/dev/null 2>&1; then
    shasum -a 256 "$1" | awk '{print $1}'
  elif command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$1" | awk '{print $1}'
  else
    echo "A SHA-256 utility (shasum or sha256sum) is required." >&2
    return 1
  fi
}

verify_model() {
  local candidate="$1"
  local actual
  actual="$(sha256_file "$candidate")"
  if [[ "$actual" != "$MODEL_SHA256" ]]; then
    echo "Model checksum mismatch for $candidate" >&2
    echo "Expected: $MODEL_SHA256" >&2
    echo "Actual:   $actual" >&2
    return 1
  fi
}

if [[ -f "$DESTINATION" ]]; then
  verify_model "$DESTINATION"
  echo "Verified $DESTINATION"
  exit 0
fi

command -v curl >/dev/null 2>&1 || {
  echo "curl is required to download $MODEL_FILENAME" >&2
  exit 1
}

mkdir -p "$(dirname "$DESTINATION")"
TEMP_FILE="$(mktemp "${DESTINATION}.download.XXXXXX")"
trap 'rm -f "$TEMP_FILE"' EXIT

echo "Downloading $MODEL_FILENAME from pinned revision $MODEL_REVISION"
curl --fail --location --retry 3 --retry-all-errors \
  --output "$TEMP_FILE" \
  "$MODEL_URL"
verify_model "$TEMP_FILE"
mv "$TEMP_FILE" "$DESTINATION"
trap - EXIT

echo "Downloaded and verified $DESTINATION"
