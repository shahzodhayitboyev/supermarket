#!/bin/sh
# Linux universal ishga tushirgich: arxitekturani o'zi tanlaydi
cd "$(dirname "$0")" || exit 1
case "$(uname -m)" in
  x86_64|amd64) exec ./Supermarket.x86_64 "$@" ;;
  aarch64|arm64) exec ./Supermarket.arm64 "$@" ;;
  *) echo "Qo'llab-quvvatlanmaydigan arxitektura: $(uname -m)"; exit 1 ;;
esac
