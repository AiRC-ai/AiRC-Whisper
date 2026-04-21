#!/usr/bin/env bash
set -Eeuo pipefail

show_help() {
  cat <<'HELP'
whisper_easy_run.sh

One-file bootstrapper for whisper.cpp.

Usage:
  ./whisper_easy_run.sh /path/to/input.mp4
  ./whisper_easy_run.sh -f /path/to/input.mp4 [options]
  ./whisper_easy_run.sh --download-only -m base.en

Options:
  -f, --file PATH           Input media file
  -m, --model NAME          Whisper model (default: base.en)
  -o, --output PATH         Output basename without extension
  --outdir DIR              Output directory (default: same dir as input)
  -d, --dir PATH            Install dir (default: $HOME/.local/share/whisper.cpp)
  -t, --threads N           Threads override
  -l, --language LANG       Language hint
  --translate               Translate to English
  --cpu-only                Disable GPU usage at runtime
  --rebuild                 Force rebuild
  --redownload              Force model re-download
  --update                  Force git pull before run
  --keep-wav                Keep converted WAV file
  --download-only           Only download selected model, then exit
  -h, --help                Show help
HELP
}

INPUT_FILE=""
MODEL_NAME="base.en"
INSTALL_DIR="$HOME/.local/share/whisper.cpp"
OUTPUT_BASE=""
OUTPUT_DIR=""
THREADS=""
LANGUAGE=""
CPU_ONLY=0
TRANSLATE=0
FORCE_REBUILD=0
FORCE_REDOWNLOAD=0
FORCE_UPDATE=0
KEEP_WAV=0
DOWNLOAD_ONLY=0
MODEL_BIN=""
TEMP_WAV=""
WHISPER_BIN=""

emit() { printf '[APP] %s\n' "$*"; }
log() { printf '%s\n' "$*"; }
warn() { printf 'Warning: %s\n' "$*" >&2; }
die() { emit "STATUS Error: $*"; printf 'Error: %s\n' "$*" >&2; exit 1; }
need_cmd() { command -v "$1" >/dev/null 2>&1; }

cleanup() {
  local exit_code=$?
  if [[ ${KEEP_WAV:-0} -ne 1 && -n "${TEMP_WAV:-}" && -f "${TEMP_WAV:-}" ]]; then
    rm -f "$TEMP_WAV" || true
  fi
  if [[ $exit_code -ne 0 ]]; then
    emit "STATUS Failed with exit code $exit_code"
  fi
}
trap cleanup EXIT

abspath() {
  local p="$1"
  if [[ -d "$p" ]]; then
    (cd "$p" && pwd)
  else
    (cd "$(dirname "$p")" && pwd)/$(basename "$p")
  fi
}

run_with_sudo_if_needed() {
  if [[ "$(id -u)" -eq 0 ]]; then
    "$@"
  elif need_cmd sudo; then
    sudo "$@"
  else
    die "Need root privileges for package installation, but sudo is not available"
  fi
}

wait_for_xcode_clt() {
  if xcode-select -p >/dev/null 2>&1; then
    return 0
  fi
  emit "STATUS Installing Xcode Command Line Tools"
  xcode-select --install >/dev/null 2>&1 || true
  until xcode-select -p >/dev/null 2>&1; do
    sleep 10
  done
}

ensure_brew_on_path() {
  if need_cmd brew; then
    return 0
  fi
  if [[ -x /opt/homebrew/bin/brew ]]; then
    eval "$(/opt/homebrew/bin/brew shellenv)"
  elif [[ -x /usr/local/bin/brew ]]; then
    eval "$(/usr/local/bin/brew shellenv)"
  fi
}

install_homebrew_macos() {
  ensure_brew_on_path
  if need_cmd brew; then
    return 0
  fi
  emit "STATUS Installing Homebrew"
  /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
  ensure_brew_on_path
  need_cmd brew || die "Homebrew installation finished but brew is still not on PATH"
}

install_deps_macos() {
  wait_for_xcode_clt
  install_homebrew_macos
  ensure_brew_on_path
  emit "STATUS Installing dependencies with Homebrew"
  brew update
  brew install git cmake ffmpeg python
}

install_deps_linux() {
  emit "STATUS Installing Linux dependencies"
  if need_cmd apt-get; then
    run_with_sudo_if_needed apt-get update
    run_with_sudo_if_needed apt-get install -y ca-certificates curl git cmake ffmpeg python3 python3-venv build-essential pkg-config
  elif need_cmd dnf; then
    run_with_sudo_if_needed dnf install -y ca-certificates curl git cmake ffmpeg python3 gcc gcc-c++ make pkgconfig
  elif need_cmd yum; then
    run_with_sudo_if_needed yum install -y ca-certificates curl git cmake ffmpeg python3 gcc gcc-c++ make pkgconfig
  elif need_cmd pacman; then
    run_with_sudo_if_needed pacman -Sy --noconfirm ca-certificates curl git cmake ffmpeg python base-devel pkgconf
  elif need_cmd zypper; then
    run_with_sudo_if_needed zypper --non-interactive install ca-certificates curl git cmake ffmpeg python3 python3-venv gcc gcc-c++ make pkg-config
  elif need_cmd brew; then
    brew update
    brew install git cmake ffmpeg python
  else
    die "Unsupported Linux package manager. Install git, cmake, ffmpeg, and python3 manually."
  fi
}

ensure_dependencies() {
  emit "STAGE dependencies"
  emit "PROGRESS 0.08"
  emit "STATUS Checking dependencies"

  local missing=0
  need_cmd git || missing=1
  need_cmd cmake || missing=1
  need_cmd ffmpeg || missing=1
  need_cmd curl || missing=1
  need_cmd python3 || need_cmd python || missing=1

  if [[ $missing -eq 0 ]]; then
    emit "STATUS Dependencies already present"
    return 0
  fi

  case "$(uname -s)" in
    Darwin) install_deps_macos ;;
    Linux) install_deps_linux ;;
    *) die "Unsupported OS: $(uname -s)" ;;
  esac

  ensure_brew_on_path || true
  need_cmd git || die "git is required"
  need_cmd cmake || die "cmake is required"
  need_cmd ffmpeg || die "ffmpeg is required"
  need_cmd curl || die "curl is required"
  need_cmd python3 || need_cmd python || die "python3 is required"
}

clone_or_update_repo() {
  emit "STAGE repository"
  emit "PROGRESS 0.18"
  mkdir -p "$(dirname "$INSTALL_DIR")"
  if [[ ! -d "$INSTALL_DIR/.git" ]]; then
    emit "STATUS Cloning whisper.cpp"
    git clone https://github.com/ggml-org/whisper.cpp.git "$INSTALL_DIR"
  else
    emit "STATUS whisper.cpp already present"
  fi
  cd "$INSTALL_DIR"
  if [[ $FORCE_UPDATE -eq 1 ]]; then
    emit "STATUS Updating whisper.cpp"
    git pull --ff-only || warn "git pull failed; continuing with current checkout"
  fi
}

build_whisper() {
  emit "STAGE build"
  emit "PROGRESS 0.34"
  cd "$INSTALL_DIR"
  local os arch
  os="$(uname -s)"
  arch="$(uname -m)"
  WHISPER_BIN="$INSTALL_DIR/build/bin/whisper-cli"

  if [[ $FORCE_REBUILD -eq 1 || ! -x "$WHISPER_BIN" ]]; then
    emit "STATUS Building whisper.cpp"
    rm -rf build
    if [[ "$os" == "Darwin" && "$arch" == "arm64" ]]; then
      emit "STATUS Apple Silicon detected: building with Metal GPU support"
      cmake -B build -DGGML_METAL=ON
    else
      cmake -B build
    fi
    cmake --build build -j --config Release
  else
    emit "STATUS Existing whisper-cli build found"
  fi

  [[ -x "$WHISPER_BIN" ]] || die "whisper-cli was not built successfully"
}

download_model() {
  emit "STAGE model"
  emit "PROGRESS 0.56"
  cd "$INSTALL_DIR"
  MODEL_BIN="$INSTALL_DIR/models/ggml-$MODEL_NAME.bin"
  if [[ $FORCE_REDOWNLOAD -eq 1 || ! -f "$MODEL_BIN" ]]; then
    emit "STATUS Downloading model: $MODEL_NAME"
    sh ./models/download-ggml-model.sh "$MODEL_NAME"
  else
    emit "STATUS Model already present: $MODEL_NAME"
  fi
  [[ -f "$MODEL_BIN" ]] || die "Model file missing after download: $MODEL_BIN"
}

convert_input() {
  emit "STAGE convert"
  emit "PROGRESS 0.72"
  local input="$1"
  TEMP_WAV="$OUTPUT_BASE.tmp.wav"
  emit "STATUS Converting input to 16 kHz mono WAV"
  ffmpeg -hide_banner -loglevel warning -y -i "$input" -ar 16000 -ac 1 -c:a pcm_s16le "$TEMP_WAV"
  [[ -f "$TEMP_WAV" ]] || die "Failed to create temporary WAV file"
}

validate_model_name() {
  case "$MODEL_NAME" in
    tiny|tiny.en|base|base.en|small|small.en|medium|medium.en|large-v1|large-v2|large-v3|large-v3-turbo) ;;
    *) warn "Model '$MODEL_NAME' may or may not exist. The downloader will decide." ;;
  esac
}

build_command() {
  CMD=("$WHISPER_BIN" -m "$MODEL_BIN" -f "$TEMP_WAV" -otxt -osrt -ovtt -oj -of "$OUTPUT_BASE")
  if [[ -n "$THREADS" ]]; then CMD+=(-t "$THREADS"); fi
  if [[ -n "$LANGUAGE" ]]; then CMD+=(-l "$LANGUAGE"); fi
  if [[ $TRANSLATE -eq 1 ]]; then CMD+=(--translate); fi
  if [[ $CPU_ONLY -eq 1 ]]; then CMD+=(--no-gpu); fi
}

run_transcription() {
  emit "STAGE transcribe"
  emit "PROGRESS 0.86"
  build_command
  if [[ "$(uname -s)" == "Darwin" && "$(uname -m)" == "arm64" && $CPU_ONLY -eq 0 ]]; then
    emit "STATUS Apple Silicon detected: transcription will use GPU via Metal when available"
  else
    emit "STATUS Running transcription"
  fi
  "${CMD[@]}"
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    -f|--file) INPUT_FILE="${2:-}"; shift 2 ;;
    -m|--model) MODEL_NAME="${2:-}"; shift 2 ;;
    -o|--output) OUTPUT_BASE="${2:-}"; shift 2 ;;
    --outdir) OUTPUT_DIR="${2:-}"; shift 2 ;;
    -d|--dir) INSTALL_DIR="${2:-}"; shift 2 ;;
    -t|--threads) THREADS="${2:-}"; shift 2 ;;
    -l|--language) LANGUAGE="${2:-}"; shift 2 ;;
    --translate) TRANSLATE=1; shift ;;
    --cpu-only) CPU_ONLY=1; shift ;;
    --rebuild) FORCE_REBUILD=1; shift ;;
    --redownload) FORCE_REDOWNLOAD=1; shift ;;
    --update) FORCE_UPDATE=1; shift ;;
    --keep-wav) KEEP_WAV=1; shift ;;
    --download-only) DOWNLOAD_ONLY=1; shift ;;
    -h|--help) show_help; exit 0 ;;
    --) shift; break ;;
    -*) die "Unknown argument: $1" ;;
    *)
      if [[ -z "$INPUT_FILE" ]]; then INPUT_FILE="$1"; shift; else die "Unexpected extra positional argument: $1"; fi
      ;;
  esac
done

if [[ -z "$INPUT_FILE" && $# -gt 0 ]]; then
  INPUT_FILE="$1"
fi

INSTALL_DIR="${INSTALL_DIR/#\~/$HOME}"
mkdir -p "$INSTALL_DIR"
INSTALL_DIR="$(cd "$INSTALL_DIR" && pwd)"

validate_model_name
emit "MODEL $MODEL_NAME"
emit "INSTALL_DIR $INSTALL_DIR"
ensure_dependencies
clone_or_update_repo

if [[ $DOWNLOAD_ONLY -eq 1 ]]; then
  download_model
  emit "STATUS Model ready: $MODEL_NAME"
  emit "PROGRESS 1.0"
  emit "STAGE done"
  exit 0
fi

[[ -n "$INPUT_FILE" ]] || { show_help; die "input file is required"; }
[[ -f "$INPUT_FILE" ]] || die "input file not found: $INPUT_FILE"
INPUT_FILE="$(abspath "$INPUT_FILE")"

if [[ -n "$OUTPUT_DIR" ]]; then
  OUTPUT_DIR="${OUTPUT_DIR/#\~/$HOME}"
  mkdir -p "$OUTPUT_DIR"
  OUTPUT_DIR="$(cd "$OUTPUT_DIR" && pwd)"
fi

if [[ -z "$OUTPUT_BASE" ]]; then
  input_dir="$(dirname "$INPUT_FILE")"
  input_name="$(basename "$INPUT_FILE")"
  input_stem="${input_name%.*}"
  safe_stem="$(printf '%s' "$input_stem" | sed 's/[^A-Za-z0-9._-]/_/g')"
  if [[ -n "$OUTPUT_DIR" ]]; then
    OUTPUT_BASE="$OUTPUT_DIR/${safe_stem}_transcript"
  else
    OUTPUT_BASE="$input_dir/${safe_stem}_transcript"
  fi
else
  OUTPUT_BASE="${OUTPUT_BASE/#\~/$HOME}"
fi

mkdir -p "$(dirname "$OUTPUT_BASE")"
OUTPUT_BASE="$(abspath "$OUTPUT_BASE")"

if [[ -n "$THREADS" ]]; then
  [[ "$THREADS" =~ ^[0-9]+$ ]] || die "--threads must be a positive integer"
  [[ "$THREADS" -ge 1 ]] || die "--threads must be >= 1"
fi

emit "INPUT $INPUT_FILE"
emit "OUTPUT_BASE $OUTPUT_BASE"
build_whisper
download_model
convert_input "$INPUT_FILE"
run_transcription
emit "PROGRESS 1.0"
emit "STAGE done"
emit "STATUS Done"
emit "OUTPUT_BASE $OUTPUT_BASE"
