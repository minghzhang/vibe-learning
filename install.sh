#!/bin/bash
# Vibe Learning：安装，或者从本地源码更新（只支持 Mac）。
#
#   bash install.sh
#
# 做的事：
#   1. 确认这台 Mac 上装了 Codex
#   2. 把程序放到 ~/.codex/skills/vibe-learning/（它同时是一个 Codex skill，输入 $vibe-learning 就能用）
#   3. 找一个 18 版以上的 Node；没有就下载官方的一份，只放在 ~/.vibe-learning/_node/，不动系统
#   4. 运行 setup.mjs：在「应用程序」里做 Vibe Learning 图标、桌面放一个快捷方式、打开首页
# 学习记录在 ~/.vibe-learning/，更新时不动。
#
# 测试用的环境变量（平时不用）：VIBE_LEARNING_SOURCE（从本地文件夹装，不下载）、VIBE_LEARNING_DIR（装到哪）、
# VIBE_LEARNING_HOME（数据目录）、VIBE_LEARNING_APP_DIR、VIBE_LEARNING_DESKTOP、VIBE_LEARNING_NO_OPEN、VIBE_LEARNING_NODE_DOWNLOAD
set -euo pipefail

# 整个脚本包在 main 里：运行时，bash 先读完整个脚本再执行
main() {

  DIR="${VIBE_LEARNING_DIR:-$HOME/.codex/skills/vibe-learning}"
  DATA="${VIBE_LEARNING_HOME:-$HOME/.vibe-learning}"
  NODE_MAJOR=22

  step() { printf '\n▶ %s\n' "$*"; }
  fail() { printf '\n✗ 没装好：%s\n' "$*" >&2; exit 1; }

  [ "$(uname -s)" = "Darwin" ] || fail "Vibe Learning 目前只支持 Mac。"

  # ---------- 1. Codex ----------
  step "检查 Codex"
  CODEX="$(command -v codex 2>/dev/null || true)"
  for c in "$HOME/.local/bin/codex" "/Applications/ChatGPT.app/Contents/Resources/codex-cli/CodexCLI.app/Contents/MacOS/codex" /opt/homebrew/bin/codex /usr/local/bin/codex; do
    if [ -z "$CODEX" ] && [ -x "$c" ]; then CODEX="$c"; fi
  done
  [ -n "$CODEX" ] || fail "这台电脑上找不到 Codex。先装好它并登录，再运行一次。"
  # 图标会记下现在的 PATH，确保里面有 codex
  export PATH="$(dirname "$CODEX"):$PATH"
  echo "  找到了：$CODEX"

  # ---------- 2. 程序 ----------
  step "安装本地 Codex 版 Vibe Learning"
  SRC="$(cd "${VIBE_LEARNING_SOURCE:-$(dirname "$0")}" && pwd -P)"
  [ -f "$SRC/codex.mjs" ] && [ -f "$SRC/serve.mjs" ] || fail "请从 Codex 版源码目录运行 bash install.sh。"
  if [ -e "$DIR" ] && [ ! -f "$DIR/codex.mjs" ]; then
    fail "$DIR 里已有其他程序，未覆盖。"
  fi
  mkdir -p "$DIR"
  DIR="$(cd "$DIR" && pwd -P)"
  if [ "$SRC" != "$DIR" ]; then
    case "$DIR/" in "$SRC/"*) fail "安装目录不能放在源码目录内。" ;; esac
    rsync -a --exclude .git --exclude .idea --exclude local --exclude node_modules "$SRC/" "$DIR/"
  fi

  # ---------- 3. Node ----------
  step "检查 Node"
  node_ok() { [ -x "$1" ] && [ "$("$1" -p 'process.versions.node.split(".")[0]' 2>/dev/null || echo 0)" -ge 18 ]; }
  NODE=""
  # VIBE_LEARNING_NODE_DOWNLOAD=1：测试用，不管有没有 Node 都下载一份
  if [ -z "${VIBE_LEARNING_NODE_DOWNLOAD:-}" ]; then
    for n in "$DATA/_node/bin/node" "$(command -v node 2>/dev/null || true)" /opt/homebrew/bin/node /usr/local/bin/node; do
      if [ -z "$NODE" ] && [ -n "$n" ] && node_ok "$n"; then NODE="$n"; fi
    done
  fi
  if [ -z "$NODE" ]; then
    case "$(uname -m)" in arm64) ARCH=arm64 ;; x86_64) ARCH=x64 ;; *) fail "不认识这台 Mac 的芯片：$(uname -m)" ;; esac
    TMPN="$(mktemp -d)"
    got=""
    # 官方源连不上时，换国内的镜像（内容一样，下面会对校验码）
    for base in "https://nodejs.org/dist/latest-v$NODE_MAJOR.x" "https://npmmirror.com/mirrors/node/latest-v$NODE_MAJOR.x"; do
      echo "  没有合适的 Node，从 $(echo "$base" | cut -d/ -f3) 下载一份（只给 Vibe Learning 用）"
      sums="$(curl -fsSL --retry 3 --retry-delay 2 --retry-all-errors --max-time 60 "$base/SHASUMS256.txt")" || continue
      file="$(printf '%s\n' "$sums" | awk -v a="darwin-$ARCH.tar.gz" '$2 ~ a"$" {print $2; exit}')"
      want="$(printf '%s\n' "$sums" | awk -v f="$file" '$2 == f {print $1; exit}')"
      [ -n "$file" ] && [ -n "$want" ] || continue
      curl -fsSL --retry 3 --retry-delay 2 --retry-all-errors --max-time 900 -o "$TMPN/$file" "$base/$file" || continue
      [ "$(shasum -a 256 "$TMPN/$file" | awk '{print $1}')" = "$want" ] || { echo "  校验码对不上，换一个源"; continue; }
      got="$TMPN/$file"; break
    done
    [ -n "$got" ] || fail "Node 下载失败，看看网络。也可以自己从 https://nodejs.org 装好 Node，再运行一次。"
    rm -rf "$DATA/_node"; mkdir -p "$DATA/_node"
    tar -xzf "$got" -C "$DATA/_node" --strip-components 1
    rm -rf "$TMPN"
    NODE="$DATA/_node/bin/node"
    node_ok "$NODE" || fail "Node 装上了却运行不了：$NODE"
  fi
  echo "  用这个：${NODE}（$("$NODE" -v)）"

  # ---------- 4. 图标、快捷方式、打开 ----------
  step "做图标，打开首页"
  "$NODE" "$DIR/setup.mjs"
}

main "$@"
