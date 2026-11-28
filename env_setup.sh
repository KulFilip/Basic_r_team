#!/usr/bin/env bash
# setup-target.sh — uniwersalny setup zmiennych target + funkcji target_curl
# Uruchamiaj: bash setup-target.sh    (NIE przez sudo, chyba że chcesz pisać do /root)
set -euo pipefail

# ==== KONFIGURACJA — edytuj tylko tutaj ====
IP="10.129.228.217"
DOMAIN="searcher.htb"
PORT=80
SCHEME=http
ENGINE="Accuweather"
LHOST="10.10.14.70"
LPORT=4444
DICT=/usr/share/seclists/Discovery/Web-Content/raft-medium-directories.txt
OUT=~/enum/$DOMAIN/phase3
# ==========================================

TARGET_FILE="$HOME/.target"
MARKER='# >>> target setup >>>'
END_MARKER='# <<< target setup <<<'

# 1) Zapis ~/.target (zmienne liczone przy source, nie teraz)
cat > "$TARGET_FILE" <<EOF
# Wygenerowano przez setup-target.sh $(date -Iseconds)
export IP="$IP"
export DOMAIN="$DOMAIN"
export PORT=$PORT
export SCHEME="$SCHEME"
export ENGINE="$ENGINE"
export LHOST="$LHOST"
export LPORT=$LPORT
export URL="\$SCHEME://\$DOMAIN:\$PORT"
export DICT="$DICT"

target_curl() { curl --resolve "\$DOMAIN:\$PORT:\$IP" "\$@"; }
EOF
echo "[+] zapisano $TARGET_FILE"

# 2) Idempotentne dopisanie source do rc
add_source() {
  local rc="$1"
  [ -f "$rc" ] || touch "$rc"
  if grep -qF "$MARKER" "$rc"; then
    echo "[=] $rc już skonfigurowany — pomijam"
  else
    {
      echo ""
      echo "$MARKER"
      echo '[ -f "$HOME/.target" ] && source "$HOME/.target"'
      echo "$END_MARKER"
    } >> "$rc"
    echo "[+] dopisano source do $rc"
  fi
}
add_source "$HOME/.bashrc"
add_source "$HOME/.zshrc"

# 3) Wczytanie do BIEŻĄCEJ powłoki (kluczowy krok!)
# shellcheck disable=SC1090
source "$TARGET_FILE"

# 4) Weryfikacja
echo
echo "=== Weryfikacja ==="
printf '  URL    = %s\n' "$URL"
printf '  IP     = %s\n' "$IP"
printf '  DOMAIN = %s\n' "$DOMAIN"
printf '  LHOST  = %s\n' "$LHOST"
printf '  LPORT  = %s\n' "$LPORT"
printf '  DICT   = %s\n' "$DICT"
if command -v target_curl >/dev/null 2>&1; then
  echo "  target_curl = OK (funkcja wczytana)"
else
  echo "  target_curl = BRAK! (source nie zadziałał)"
  exit 1
fi

# 5) Szybki test HTTP (nie przerywa skryptu)
echo
echo "=== Test HTTP ==="
target_curl -s -o /dev/null -w "  HTTP %{http_code} — %{url_effective}\n" "$URL/__missing" \
  || echo "  [!] brak odpowiedzi — sprawdź osiągalność hosta"
