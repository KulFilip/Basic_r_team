#bASIC ENUM
mkdir -p ~/enum/$DOMAIN/{phase1,phase2,phase3,phase4}

# 1. Nagłówki HTTP — Server, X-Powered-By, cookies
target_curl -sI "$URL" | tee ~/enum/$DOMAIN/phase1/headers.txt

# 2. Strona główna — pełny HTML
target_curl -s "$URL/" -o ~/enum/$DOMAIN/phase1/index.html
wc -c ~/enum/$DOMAIN/phase1/index.html    # jeśli 0 → sprawdź czy nie ma redirectu

# 3. Fingerprint technologii
whatweb -a 3 "$URL" | tee ~/enum/$DOMAIN/phase1/whatweb.txt

# 4. Standardowe pliki „meta” — robots, sitemap, security.txt
for p in robots.txt sitemap.xml .well-known/security.txt favicon.ico; do
  echo "--- /$p ---"
  target_curl -s -o /dev/null -w "%{http_code} %{size_download}\n" "$URL/$p"
done

# 5. Wycieki — .git, .env, .htaccess, backupy
for p in .git/HEAD .git/config .env .htaccess .htpasswd \
         index.php.bak index.html.bak backup.zip www.zip src.zip \
         config.php config.php.bak; do
  code=$(target_curl -s -o /dev/null -w "%{http_code}" "$URL/$p")
  [[ "$code" != "404" ]] && echo "$code  /$p"
done
