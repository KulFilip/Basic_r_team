#!/usr/bin/env bash
# auto-enum.sh — standardowy łańcuch enumeracji dla CTF/HTB
# Wymaga: nmap, ffuf, whatweb, nuclei (opcjonalnie gobuster)
set -euo pipefail

# ---- 1. Wczytaj target (z ~/.target lub argumentów) --------------------
if [ -f "$HOME/.target" ]; then
  # shellcheck disable=SC1090
  source "$HOME/.target"
fi

IP="${1:-${IP:-}}"
DOMAIN="${2:-${DOMAIN:-}}"
URL="${3:-${URL:-}}"
DICT="${DICT:-/usr/share/wordlists/dirb/common.txt}"

if [[ -z "$IP" ]]; then
  echo "[!] Brak IP. Podaj: $0 <IP> [DOMAIN] [URL] albo ustaw w ~/.target" >&2
  exit 1
fi
if [[ -z "$URL" && -n "$DOMAIN" ]]; then
  URL="http://${DOMAIN}:80"
fi
if [[ -z "$URL" ]]; then
  URL="http://${IP}"
fi

OUT="enum_${IP}_$(date +%Y%m%d_%H%M%S)"
mkdir -p "$OUT"/{nmap,web,nuclei}

echo "[*] Target: IP=$IP DOMAIN=${DOMAIN:-<brak>} URL=$URL"
echo "[*] Wyniki: $OUT"

# ---- 2. Szybki skan wszystkich portów TCP ------------------------------
echo "[*] nmap: full TCP scan..."
nmap -p- --min-rate 5000 -T4 -Pn -oG "$OUT/nmap/full_tcp.gnmap" "$IP" >/dev/null 2>&1 || true

# Wyciągnij otwarte porty
OPEN_PORTS=$(grep -oP '\d+(?=/open)' "$OUT/nmap/full_tcp.gnmap" | sort -nu | paste -sd, -)
if [[ -z "$OPEN_PORTS" ]]; then
  echo "[!] Brak otwartych portów TCP — kończę." >&2
  exit 0
fi
echo "[+] Otwarte porty: $OPEN_PORTS"

# ---- 3. Skan usług i skryptów NSE na otwartych portach -----------------
echo "[*] nmap: service/version scan..."
nmap -sV -sC -p "$OPEN_PORTS" -T3 -Pn -oA "$OUT/nmap/services" "$IP" >/dev/null 2>&1 || true

# ---- 4. Enumeracja web (jeśli jest port HTTP/HTTPS) --------------------
for port in $(echo "$OPEN_PORTS" | tr ',' ' '); do
  # heurystyka: typowe porty web
  if [[ "$port" =~ ^(80|443|8000|8080|8443|8888|3000|5000)$ ]]; then
    scheme="http"
    [[ "$port" == "443" || "$port" == "8443" ]] && scheme="https"
    base="${scheme}://${DOMAIN:-$IP}:${port}"

    echo "[*] Web na $base — whatweb + ffuf"

    # whatweb (jeśli jest)
    if command -v whatweb >/dev/null 2>&1; then
      whatweb -a 3 "$base" > "$OUT/web/whatweb_${port}.txt" 2>&1 || true
    fi

    # ffuf — katalogi
    if command -v ffuf >/dev/null 2>&1; then
      ffuf -u "${base}/FUZZ" -w "$DICT" \
        -mc 200,204,301,302,307,401,403 \
        -t 50 -timeout 10 \
        -o "$OUT/web/ffuf_${port}.json" -of json \
        >/dev/null 2>&1 || true
      echo "    ffuf → $OUT/web/ffuf_${port}.json"
    else
      echo "    [!] ffuf nie znaleziony — pomijam"
    fi
  fi
done

# ---- 5. Skan podatności nuclei (jeśli jest) ---------------------------
if command -v nuclei >/dev/null 2>&1; then
  echo "[*] nuclei: skan podatności..."
  nuclei -u "$URL" \
    -severity critical,high,medium \
    -o "$OUT/nuclei/results.txt" \
    -silent 2>/dev/null || true
  echo "    nuclei → $OUT/nuclei/results.txt"
else
  echo "[i] nuclei nie znaleziony — pomijam (zainstaluj: go install -v github.com/projectdiscovery/nuclei/v3/cmd/nuclei@latest)"
fi

echo
echo "[✓] Gotowe. Przejrzyj: $OUT/"
echo "    - $OUT/nmap/services.nmap"
echo "    - $OUT/web/ (whatweb, ffuf)"
echo "    - $OUT/nuclei/results.txt (jeśli nuclei był dostępny)"
