#!/usr/bin/env bash
# Veri hattı uyarısını tek bir açık issue'da toplar: açık "veri-uyarisi" issue'su varsa yorum ekler,
# yoksa yenisini açar. Issue açmak/yorumlamak repo sahiplerine GitHub bildirimi (e-posta) gönderir.
# Kullanım: post-alert.sh <body-file>   (GH_TOKEN ortamda olmalı)
set -euo pipefail

body_file="${1:?kullanım: post-alert.sh <body-file>}"
[ -s "$body_file" ] || { echo "uyarı gövdesi boş: $body_file" >&2; exit 1; }

gh label create veri-uyarisi --color d93f0b --description "Otomatik veri hattı uyarısı" 2>/dev/null || true
existing=$(gh issue list --label veri-uyarisi --state open --json number --jq '.[0].number // empty')
if [ -n "$existing" ]; then
  gh issue comment "$existing" --body-file "$body_file"
else
  gh issue create --title "Veri hattı uyarısı" --label veri-uyarisi --body-file "$body_file"
fi
