#!/bin/bash
set -euo pipefail
veritysetup format "$1" "$1.verity" | tee "$1.verity.info"
echo "Добавь в параметры загрузки: roothash=$(awk '/Root hash/{print $3}' "$1.verity.info")"
