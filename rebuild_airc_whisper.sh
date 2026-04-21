#!/usr/bin/env bash
set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
cd "$SCRIPT_DIR"

APP="AiRC Whisper.app"
ZIP="AiRC-Whisper-macOS-arm64.zip"
SRC_DIR=".whisper_easy_app_build"
SWIFT_SRC="$SRC_DIR/main.swift"
CONVERTER_SRC="$SRC_DIR/media_convert.swift"
RUNNER="$APP/Contents/Resources/whisper_bundled_run.sh"
PLIST="$APP/Contents/Info.plist"
BIN_OUT="$APP/Contents/MacOS/AiRCWhisper"
CONVERTER_BIN="$APP/Contents/Resources/runtime/bin/airc-media-convert"
ICONSET_DIR=".airc_whisper_build/AiRCWhisper.iconset"
ICON_SOURCE=".airc_whisper_build/AiRCWhisper-source.png"
ICON_PNG="$APP/Contents/Resources/AiRCWhisper.png"
ICON_ICNS="$APP/Contents/Resources/AiRCWhisper.icns"

[ -f "$SWIFT_SRC" ] || { echo "Swift source not found: $SWIFT_SRC" >&2; exit 1; }
[ -f "$CONVERTER_SRC" ] || { echo "Converter source not found: $CONVERTER_SRC" >&2; exit 1; }

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources/runtime/bin" "$APP/Contents/Resources/runtime/lib" "$APP/Contents/Resources/runtime/models" "$APP/Contents/Resources/model-tools"

if [ -f whisper.cpp/CMakeLists.txt ] && [ -d whisper.cpp/src ] && [ -d whisper.cpp/ggml ]; then
  SOURCE_DIR="whisper.cpp"
else
  SOURCE_DIR="."
fi

BUILD_DIR="$SOURCE_DIR/build-airc-nocoreml"
if ! { [ -x "$BUILD_DIR/bin/whisper-cli" ] && [ -f "$BUILD_DIR/CMakeCache.txt" ] && grep -q '^WHISPER_COREML:BOOL=OFF' "$BUILD_DIR/CMakeCache.txt"; }; then
  CMAKE_BIN="$(command -v cmake || true)"
  if [ -z "$CMAKE_BIN" ]; then
    for p in /opt/homebrew/bin/cmake /usr/local/bin/cmake; do
      if [ -x "$p" ]; then CMAKE_BIN="$p"; break; fi
    done
  fi
  [ -n "$CMAKE_BIN" ] || { echo "cmake not found" >&2; exit 1; }
  "$CMAKE_BIN" -S "$SOURCE_DIR" -B "$BUILD_DIR" \
    -DWHISPER_COREML=OFF \
    -DGGML_METAL=ON \
    -DBUILD_SHARED_LIBS=ON \
    -DWHISPER_BUILD_TESTS=OFF \
    -DWHISPER_BUILD_SERVER=OFF
  "$CMAKE_BIN" --build "$BUILD_DIR" --config Release -j
fi

ABS_BUILD_DIR="$(cd "$BUILD_DIR" && pwd)"

MODEL_SRC=""
for p in "$SOURCE_DIR/models/ggml-base.en.bin" whisper.cpp/models/ggml-base.en.bin models/ggml-base.en.bin; do
  if [ -f "$p" ]; then MODEL_SRC="$p"; break; fi
done
[ -n "$MODEL_SRC" ] || { echo "base.en model not found" >&2; exit 1; }

cp "$BUILD_DIR/bin/whisper-cli" "$APP/Contents/Resources/runtime/bin/whisper-cli"
chmod +x "$APP/Contents/Resources/runtime/bin/whisper-cli"
cp "$MODEL_SRC" "$APP/Contents/Resources/runtime/models/ggml-base.en.bin"
if [ -f "$SOURCE_DIR/models/download-ggml-model.sh" ]; then
  cp "$SOURCE_DIR/models/download-ggml-model.sh" "$APP/Contents/Resources/model-tools/"
elif [ -f whisper.cpp/models/download-ggml-model.sh ]; then
  cp whisper.cpp/models/download-ggml-model.sh "$APP/Contents/Resources/model-tools/"
elif [ -f models/download-ggml-model.sh ]; then
  cp models/download-ggml-model.sh "$APP/Contents/Resources/model-tools/"
fi
chmod +x "$APP/Contents/Resources/model-tools/download-ggml-model.sh" 2>/dev/null || true

if [ -f "$ICON_SOURCE" ] && command -v sips >/dev/null 2>&1; then
  rm -rf "$ICONSET_DIR"
  mkdir -p "$ICONSET_DIR"
  while read -r name size; do
    [ -n "$name" ] || continue
    sips -z "$size" "$size" "$ICON_SOURCE" --out "$ICONSET_DIR/$name" >/dev/null
  done <<'EOF'
icon_16x16.png 16
icon_16x16@2x.png 32
icon_32x32.png 32
icon_32x32@2x.png 64
icon_128x128.png 128
icon_128x128@2x.png 256
icon_256x256.png 256
icon_256x256@2x.png 512
icon_512x512.png 512
icon_512x512@2x.png 1024
EOF
elif [ ! -f "$ICON_SOURCE" ]; then
  echo "Note: private branding icon not found at $ICON_SOURCE; using the default app icon."
fi

if [ -f "$ICONSET_DIR/icon_512x512@2x.png" ]; then
  cp "$ICONSET_DIR/icon_512x512@2x.png" "$ICON_PNG"
fi
if [ -d "$ICONSET_DIR" ] && command -v iconutil >/dev/null 2>&1; then
  iconutil -c icns "$ICONSET_DIR" -o "$ICON_ICNS" 2>/dev/null || true
fi

find "$BUILD_DIR" -type f \( -name "libwhisper*.dylib" -o -name "libggml*.dylib" \) | while IFS= read -r lib; do
  base=$(basename "$lib")
  cp "$lib" "$APP/Contents/Resources/runtime/lib/$base"
  chmod u+w "$APP/Contents/Resources/runtime/lib/$base" || true
  install_name_tool -id "@rpath/$base" "$APP/Contents/Resources/runtime/lib/$base" 2>/dev/null || true
done

find "$BUILD_DIR" -type l -name "lib*.dylib" | while IFS= read -r link; do
  link_name=$(basename "$link")
  link_target=$(readlink "$link")
  target_base=$(basename "$link_target")
  source_copy="$APP/Contents/Resources/runtime/lib/$target_base"
  alias_copy="$APP/Contents/Resources/runtime/lib/$link_name"
  if [ -f "$source_copy" ] && [ ! -e "$alias_copy" ]; then
    # Ship compatibility names as real dylib files so zipped app bundles
    # still work after Finder unzip on another Mac.
    cp "$source_copy" "$alias_copy"
    chmod u+w "$alias_copy" || true
    install_name_tool -id "@rpath/$link_name" "$alias_copy" 2>/dev/null || true
  fi
done

copy_closure() {
  local target="$1"
  local kind="$2"
  local deps dep base dst
  deps=$(otool -L "$target" | tail -n +2 | awk '{print $1}')
  while IFS= read -r dep; do
    [ -z "$dep" ] && continue
    case "$dep" in
      /opt/homebrew/*|/usr/local/*)
        base=$(basename "$dep")
        dst="$APP/Contents/Resources/runtime/lib/$base"
        if [ ! -f "$dst" ]; then
          cp "$dep" "$dst"
          chmod u+w "$dst" || true
          install_name_tool -id "@rpath/$base" "$dst" 2>/dev/null || true
          copy_closure "$dst" lib
        fi
        install_name_tool -change "$dep" "@rpath/$base" "$target" 2>/dev/null || true
        ;;
      *)
        case "$dep" in
          *libwhisper*.dylib|*libggml*.dylib)
            if [ -f "$dep" ]; then
              base=$(basename "$dep")
              dst="$APP/Contents/Resources/runtime/lib/$base"
              if [ ! -f "$dst" ]; then
                cp "$dep" "$dst"
                chmod u+w "$dst" || true
                install_name_tool -id "@rpath/$base" "$dst" 2>/dev/null || true
                copy_closure "$dst" lib
              fi
              install_name_tool -change "$dep" "@rpath/$base" "$target" 2>/dev/null || true
            fi
            ;;
        esac
        ;;
    esac
  done <<EOF
$deps
EOF
  if [ "$kind" = lib ]; then
    install_name_tool -add_rpath "@loader_path" "$target" 2>/dev/null || true
    install_name_tool -add_rpath "@loader_path/." "$target" 2>/dev/null || true
  else
    install_name_tool -add_rpath "@executable_path/../lib" "$target" 2>/dev/null || true
  fi
}

copy_closure "$APP/Contents/Resources/runtime/bin/whisper-cli" bin
for lib in "$APP/Contents/Resources/runtime/lib"/*.dylib; do
  [ -e "$lib" ] || continue
  copy_closure "$lib" lib
done

delete_stale_rpaths() {
  local target="$1"
  shift
  local stale
  for stale in "$@"; do
    install_name_tool -delete_rpath "$stale" "$target" 2>/dev/null || true
  done
}

STALE_RPATHS=(
  "$ABS_BUILD_DIR/src"
  "$ABS_BUILD_DIR/ggml/src"
  "$ABS_BUILD_DIR/ggml/src/ggml-blas"
  "$ABS_BUILD_DIR/ggml/src/ggml-metal"
)

delete_stale_rpaths "$APP/Contents/Resources/runtime/bin/whisper-cli" "${STALE_RPATHS[@]}"
for lib in "$APP/Contents/Resources/runtime/lib"/*.dylib; do
  [ -e "$lib" ] || continue
  delete_stale_rpaths "$lib" "${STALE_RPATHS[@]}"
done

cat > "$PLIST" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleDevelopmentRegion</key><string>en</string>
<key>CFBundleDisplayName</key><string>AiRC Whisper</string>
<key>CFBundleExecutable</key><string>AiRCWhisper</string>
<key>CFBundleIconFile</key><string>AiRCWhisper</string>
<key>CFBundleIdentifier</key><string>ai.airc.whisper</string>
<key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
<key>CFBundleName</key><string>AiRC Whisper</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>6.0</string>
<key>CFBundleVersion</key><string>60</string>
<key>LSApplicationCategoryType</key><string>public.app-category.productivity</string>
<key>LSMinimumSystemVersion</key><string>13.0</string>
<key>NSHighResolutionCapable</key><true/>
<key>NSSupportsAutomaticGraphicsSwitching</key><true/>
</dict></plist>
PLIST

cat > "$RUNNER" <<'BASH'
#!/usr/bin/env bash
set -Eeuo pipefail
emit() { printf '[APP] %s\n' "$*"; }
die() { emit "STATUS Error: $*"; printf 'Error: %s\n' "$*" >&2; exit 1; }

MODEL_NAME="base.en"
INPUT_FILE=""
INPUT_WAV=""
INPUT_ORIGINAL=""
OUTPUT_BASE=""
LANGUAGE=""
THREADS=""
TRANSLATE=0
CPU_ONLY=0
KEEP_WAV=0
DOWNLOAD_ONLY=0

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
RUNTIME_DIR="$SCRIPT_DIR/runtime"
BIN_DIR="$RUNTIME_DIR/bin"
LIB_DIR="$RUNTIME_DIR/lib"
BUNDLE_MODEL_DIR="$RUNTIME_DIR/models"
TOOLS_DIR="$SCRIPT_DIR/model-tools"
APP_SUPPORT="$HOME/Library/Application Support/WhisperEasyRun"
APP_MODEL_DIR="$APP_SUPPORT/models"
FETCH_ROOT="$APP_SUPPORT/model-fetcher"
TMP_DIR="$APP_SUPPORT/tmp"
mkdir -p "$APP_MODEL_DIR" "$FETCH_ROOT/models" "$TMP_DIR"

WHISPER_BIN="$BIN_DIR/whisper-cli"
MEDIA_CONVERTER_BIN="$BIN_DIR/airc-media-convert"
export DYLD_LIBRARY_PATH="$LIB_DIR:__LB__DYLD_LIBRARY_PATH-__RB__"
export PATH="$BIN_DIR:$PATH"

while [[ $# -gt 0 ]]; do
  case "$1" in
    -f|--file) INPUT_FILE="__LB__2-__RB__"; shift 2 ;;
    --input-wav) INPUT_WAV="${2-}"; shift 2 ;;
    --input-original) INPUT_ORIGINAL="${2-}"; shift 2 ;;
    -m|--model) MODEL_NAME="__LB__2-__RB__"; shift 2 ;;
    -o|--output) OUTPUT_BASE="__LB__2-__RB__"; shift 2 ;;
    -l|--language) LANGUAGE="__LB__2-__RB__"; shift 2 ;;
    -t|--threads) THREADS="__LB__2-__RB__"; shift 2 ;;
    --translate) TRANSLATE=1; shift ;;
    --cpu-only) CPU_ONLY=1; shift ;;
    --keep-wav) KEEP_WAV=1; shift ;;
    --download-only) DOWNLOAD_ONLY=1; shift ;;
    -h|--help) exit 0 ;;
    --) shift; break ;;
    -*) die "Unknown argument: $1" ;;
    *) if [[ -z "$INPUT_FILE" ]]; then INPUT_FILE="$1"; shift; else die "Unexpected extra argument: $1"; fi ;;
  esac
done

ensure_model() {
  local model="$1"
  local bundled="$BUNDLE_MODEL_DIR/ggml-__LB__model__RB__.bin"
  local appcopy="$APP_MODEL_DIR/ggml-__LB__model__RB__.bin"
  local fetched="$FETCH_ROOT/models/ggml-__LB__model__RB__.bin"
  mkdir -p "$APP_MODEL_DIR" "$FETCH_ROOT/models"
  if [[ -f "$bundled" ]]; then
    emit "STATUS Model already bundled: $model" >&2
    printf '%s\n' "$bundled"
    return 0
  fi
  if [[ -f "$appcopy" ]]; then
    emit "STATUS Model already downloaded: $model" >&2
    printf '%s\n' "$appcopy"
    return 0
  fi
  emit "STAGE model" >&2
  emit "PROGRESS 0.56" >&2
  emit "STATUS Downloading model: $model" >&2
  rm -rf "$FETCH_ROOT"
  mkdir -p "$FETCH_ROOT/models"
  cp -R "$TOOLS_DIR/." "$FETCH_ROOT/"
  (
    cd "$FETCH_ROOT"
    sh ./download-ggml-model.sh "$model" "$FETCH_ROOT/models"
  )
  fetched="$FETCH_ROOT/models/ggml-__LB__model__RB__.bin"
  if [[ ! -f "$fetched" && -f "$FETCH_ROOT/ggml-__LB__model__RB__.bin" ]]; then
    mv -f "$FETCH_ROOT/ggml-__LB__model__RB__.bin" "$fetched"
  fi
  [[ -f "$fetched" ]] || die "Model download failed: $model"
  cp -f "$fetched" "$appcopy"
  emit "STATUS Model ready: $model" >&2
  emit "PROGRESS 1.00" >&2
  printf '%s\n' "$appcopy"
}

MODEL_BIN="$(ensure_model "$MODEL_NAME")"
if [[ $DOWNLOAD_ONLY -eq 1 ]]; then
  emit "DONE"
  exit 0
fi

[[ -n "$INPUT_WAV" || -n "$INPUT_FILE" ]] || die "No input file provided"

TRANSCRIBE_FILE=""
SOURCE_FILE=""

if [[ -n "$INPUT_WAV" ]]; then
  [[ -f "$INPUT_WAV" ]] || die "Prepared WAV not found: $INPUT_WAV"
  TRANSCRIBE_FILE="$INPUT_WAV"
  if [[ -n "$INPUT_ORIGINAL" && -f "$INPUT_ORIGINAL" ]]; then
    SOURCE_FILE="$INPUT_ORIGINAL"
  else
    SOURCE_FILE="$INPUT_WAV"
  fi
else
  [[ -f "$INPUT_FILE" ]] || die "Input file not found: $INPUT_FILE"
  SOURCE_FILE="$INPUT_FILE"
fi

if [[ -z "$OUTPUT_BASE" ]]; then
  input_dir="$(dirname "$SOURCE_FILE")"
  input_name="$(basename "$SOURCE_FILE")"
  input_stem="__LB__input_name%.*__RB__"
  safe_stem="$(printf '%s' "$input_stem" | sed 's/[^A-Za-z0-9._-]/_/g')"
  OUTPUT_BASE="$input_dir/__LB__safe_stem__RB___transcript"
fi
mkdir -p "$(dirname "$OUTPUT_BASE")"
TEMP_WAV="$TMP_DIR/$(basename "$OUTPUT_BASE").wav"
CLEANUP_WAV=0
cleanup() {
  if [[ $CLEANUP_WAV -eq 1 && $KEEP_WAV -ne 1 && -f "$TEMP_WAV" ]]; then rm -f "$TEMP_WAV"; fi
}
trap cleanup EXIT

if [[ -z "$TRANSCRIBE_FILE" ]]; then
  emit "STAGE convert"
  emit "PROGRESS 0.70"
  emit "STATUS Converting media with macOS AVFoundation"
  [[ -x "$MEDIA_CONVERTER_BIN" ]] || die "Bundled AVFoundation converter is missing"
  "$MEDIA_CONVERTER_BIN" "$INPUT_FILE" "$TEMP_WAV" || die "AVFoundation conversion failed"
  [[ -f "$TEMP_WAV" ]] || die "Converted WAV missing"
  TRANSCRIBE_FILE="$TEMP_WAV"
  CLEANUP_WAV=1
fi

emit "STAGE transcribe"
emit "PROGRESS 0.80"
emit "STATUS Running transcription"
CMD=("$WHISPER_BIN" -m "$MODEL_BIN" -f "$TRANSCRIBE_FILE" -otxt -osrt -ovtt -oj -of "$OUTPUT_BASE" -mc 0 -sns)
if [[ -n "$THREADS" ]]; then CMD+=(-t "$THREADS"); fi
if [[ -n "$LANGUAGE" ]]; then
  CMD+=(-l "$LANGUAGE")
elif [[ $TRANSLATE -eq 1 ]]; then
  CMD+=(-l auto)
else
  CMD+=(-l en)
fi
if [[ $TRANSLATE -eq 1 ]]; then CMD+=(--translate); fi
if [[ $CPU_ONLY -eq 1 ]]; then CMD+=(--no-gpu); fi
"__LB__CMD[@]__RB__" || die "whisper-cli failed"

emit "PROGRESS 1.00"
emit "STATUS Complete"
emit "OUTPUT $OUTPUT_BASE.txt"
emit "OUTPUT $OUTPUT_BASE.srt"
emit "OUTPUT $OUTPUT_BASE.vtt"
emit "OUTPUT $OUTPUT_BASE.json"
emit "DONE"
BASH

python3 - <<'PY'
from pathlib import Path
p = Path("AiRC Whisper.app/Contents/Resources/whisper_bundled_run.sh")
text = p.read_text().replace('__LB__', "${").replace('__RB__', '}')
p.write_text(text)
PY
chmod +x "$RUNNER"

swiftc "$SWIFT_SRC" -O -framework AppKit -o "$BIN_OUT"
swiftc -parse-as-library "$CONVERTER_SRC" -O -framework AVFoundation -o "$CONVERTER_BIN"
chmod +x "$BIN_OUT"
chmod +x "$CONVERTER_BIN"

if command -v codesign >/dev/null 2>&1; then
  xattr -cr "$APP" 2>/dev/null || true
  for dylib in "$APP/Contents/Resources/runtime/lib"/*.dylib; do
    [ -e "$dylib" ] || continue
    codesign --force --sign - --timestamp=none "$dylib" || true
  done
  for bin in "$APP/Contents/Resources/runtime/bin/whisper-cli" "$CONVERTER_BIN" "$BIN_OUT"; do
    [ -e "$bin" ] || continue
    codesign --force --sign - --timestamp=none "$bin" || true
  done
  codesign --force --deep --sign - --timestamp=none "$APP" || true
fi

rm -f "$ZIP"
xattr -cr "$APP" 2>/dev/null || true
/usr/bin/zip -qry -X "$ZIP" "$APP"

test -d "$APP"
test -x "$BIN_OUT"
test -x "$RUNNER"
test -x "$CONVERTER_BIN"
test -x "$APP/Contents/Resources/runtime/bin/whisper-cli"
test -f "$APP/Contents/Resources/runtime/models/ggml-base.en.bin"
echo READY
find "$APP/Contents/Resources/runtime" -maxdepth 2 -type f | sort
