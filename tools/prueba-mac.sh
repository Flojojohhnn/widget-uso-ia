#!/bin/bash
# Instala el widget en una Mac de prueba, lo abre en cada situación y saca capturas.
# Usa el Claude Code oficial con una sesión FALSA contra el servidor de prueba local. Uso: prueba-mac.sh <dmg> <salida>
dmg="$1"; mkdir -p "$2"; salida="$(cd "$2" && pwd)"; aqui="$(cd "$(dirname "$0")" && pwd)"; mock="$aqui/mock"
app="/Applications/Uso IA.app"; datos="$HOME/Library/Application Support/UsoIA"; tmp="$(mktemp -d)"; fallas=0; puerto=8900; srv=
swiftc -O "$aqui/raton.swift" -o "$tmp/raton" || exit 1
raton() { "$tmp/raton" "$@"; }
ver() { if [ "$1" = 0 ]; then echo "  bien   $2"; else fallas=$((fallas+1)); echo "  FALLA  $2"; fi; }
foto() { screencapture -x "$salida/$1.png" 2>/dev/null || echo "  (sin captura $1)"; }
registro() { cat "$datos/registro.txt" 2>/dev/null; }
marco() { raton marcos "Uso IA" | awk '$4 > 250 && $5 > 100 {print $2,$3,$4,$5; exit}'; }
# Desde macOS 26 los íconos los dibuja el Centro de control: se le pregunta la posición a la accesibilidad.
item() {
  raton marcos "Uso IA" | awk '$1 == 25 && $5 < 50 {print $2,$3,$4,$5; f=1; exit} END {exit !f}' && return
  local n p; for n in 2 1; do p=$(perl -e 'alarm 8; exec @ARGV' osascript -e "tell application \"System Events\" to tell process \"UsoIA\" to get {position, size} of menu bar item 1 of menu bar $n" 2>"$tmp/ax.txt") && [ -n "$p" ] && set -- ${p//,/} && [ "$3" -gt 40 ] && { echo "$1 $2 $3 $4"; return; }; done
  sed 's/^/  accesibilidad: /' "$tmp/ax.txt" >&2
}
menu() { raton marcos "Uso IA" | awk '$1 == 101 {f=1} END {exit !f}'; }
# Si la Terminal no abre, distingue si es el widget o la Mac de prueba.
diagnostico() {
  sample UsoIA 2 -file "$salida/muestra-$RANDOM.txt" >/dev/null 2>&1; ls -la@ "$datos/trabajo" | sed 's/^/    /'
  log show --last 2m --style compact --predicate 'process == "UsoIA" OR process == "syspolicyd" OR process == "launchservicesd" OR process == "CoreServicesUIAgent"' 2>/dev/null | tail -400 > "$salida/registro-macos-$RANDOM.txt"
  local t=$SECONDS; perl -e 'alarm 60; exec @ARGV' open -a Terminal; echo "    abrir la Terminal a mano: código $?, $((SECONDS-t)) s"
  hasta 30 pgrep -x Terminal; echo "    Terminal andando: $(pgrep -x Terminal || echo no), $((SECONDS-t)) s"
}
escape() { osascript -e 'tell application "System Events" to key code 53' 2>/dev/null; sleep 1; }
# hasta <segundos> <orden>: espera a que se cumpla
hasta() { local n=$1; shift; for _ in $(seq 1 "$n"); do "$@" >/dev/null 2>&1 && return 0; sleep 1; done; return 1; }
cerrar() { pkill -x UsoIA; for _ in 1 2 3 4 5 6; do pgrep -x UsoIA >/dev/null || return; sleep 0.5; done; pkill -9 -x UsoIA; }
sesion() { mkdir -p "$1"; [ "$2" = si ] && printf '{"claudeAiOauth":{"accessToken":"falso","refreshToken":"falso","expiresAt":%s000,"scopes":["user:inference","user:profile"],"subscriptionType":"pro","rateLimitTier":"default_claude_ai"}}' $(($(date +%s)+28800)) > "$1/.credentials.json"; }
# escena <nombre> <modo del servidor> <config> [sesión si|no] [conservar datos si|no] [argumento]
escena() {
  echo "== $1"; cerrar; [ -n "$srv" ] && { kill "$srv"; wait "$srv"; } 2>/dev/null
  [ "$5" = si ] || rm -rf "$datos"; mkdir -p "$datos"
  cfg="$tmp/claude-$1"; sesion "$cfg" "${4:-si}"
  [ -n "$3" ] && printf '%s' "$3" > "$datos/config.json"
  puerto=$((puerto+1)); (cd "$mock" && MODE=$2 PORT=$puerto exec node proxy.js >"$tmp/srv.txt" 2>&1) & srv=$!; sleep 1
  open --env CLAUDE_CONFIG_DIR="$cfg" --env HTTPS_PROXY="$proxy$([ -n "$proxy" ] && echo $puerto)" --env NODE_EXTRA_CA_CERTS="$mock/ca.crt" -a "$app" ${6:+--args "$6"}
  for _ in $(seq 1 "${seg:-40}"); do sleep 0.7; [ -s "$datos/registro.txt" ] && break; done; sleep 2; foto "$1"
}
proxy=http://127.0.0.1:
base='"gpt":false'
sw_vers; uname -m; claude --version

echo "== instalar"
hdiutil attach -nobrowse -quiet "$dmg"; ls "/Volumes/Uso IA"; ditto "/Volumes/Uso IA/Uso IA.app" "$app"; hdiutil detach -quiet "/Volumes/Uso IA"
codesign --verify --deep --strict "$app"; ver $? "la app está íntegra"
lipo -archs "$app/Contents/MacOS/UsoIA"; du -sh "$app"; ls -l "$dmg" | awk '{print "  descarga: " $5/1048576 " MB"}'

escena 01-flotante ok "{$base}"
registro; registro | grep -q 'Claude: Ok'; ver $? 'lee los porcentajes con el Claude Code oficial'
u=$(python3 -c 'import json,sys; print(",".join(str(int(m["usado"])) for m in json.load(open(sys.argv[1]))["claude"]["medidores"]))' "$datos/ultimo-dato.json"); [ "$u" = 37,61,84 ]; ver $? "porcentajes: $u"
read -r x y w h <<<"$(marco)"; read -r l t r b <<<"$(raton pantalla)"
[ "$((x+w))" = "$((r-16))" ] && [ "$((y+h))" = "$((b-16))" ]; ver $? "abajo a la derecha: $x,$y ${w}x$h en $l,$t,$r,$b"
grep -q '"idioma":"en"' "$datos/config.json"; ver $? 'abre en inglés'
[ -n "$(item)" ]; ver $? "ícono en la barra de menú: $(item)"
! grep -rqE 'falso|accessToken|Bearer' "$datos"; ver $? 'no guarda nada de la sesión en sus archivos'
sleep 10; ps -o rss=,time= -p "$(pgrep -x UsoIA)" | awk '{print "  memoria: " int($1/1024) " MB; CPU acumulada " $2}'
top -l 2 -s 10 -pid "$(pgrep -x UsoIA)" -stats cpu | tail -1 | awk '{print "  CPU en reposo: " $1 " %"}'

echo "== arrastrar"
raton arrastrar $((x+60)) $((y+70)) $((x-240)) $((y-130)); sleep 1; read -r x2 y2 _ _ <<<"$(marco)"
[ "$x2" -lt "$((x-200))" ] && [ "$y2" -lt "$((y-80))" ]; ver $? "se movió a $x2,$y2"; foto 02-movido
cerrar; open --env CLAUDE_CONFIG_DIR="$cfg" --env HTTPS_PROXY="$proxy$puerto" --env NODE_EXTRA_CA_CERTS="$mock/ca.crt" -a "$app"; sleep 4
read -r x3 y3 _ _ <<<"$(marco)"; [ "${x3:-0}" -ge "$((x2-3))" ] && [ "${x3:-0}" -le "$((x2+3))" ] && [ "${y3:-0}" -ge "$((y2-3))" ] && [ "${y3:-0}" -le "$((y2+3))" ]; ver $? "al reabrir vuelve al mismo lugar: $x3,$y3"
raton derecho $((x3+60)) $((y3+70)); sleep 1; foto 03-menu; menu; ver $? 'el clic derecho abre el menú'; escape
read -r ix iy iw ih <<<"$(item)"; raton tocar $((ix+iw/2)) $((iy+ih/2)); sleep 1; [ -z "$(marco)" ]; ver $? 'tocar el ícono lo oculta'
raton tocar $((ix+iw/2)) $((iy+ih/2)); sleep 1; [ -n "$(marco)" ]; ver $? 'y volver a tocarlo lo muestra'
raton derecho $((ix+iw/2)) $((iy+ih/2)); sleep 1; menu; ver $? 'el clic derecho en el ícono abre el menú'; escape

escena 04-barra-de-menu ok "{$base,\"enBarra\":true}"
read -r ix iy iw ih <<<"$(item)"; [ "${iw:-0}" -gt 100 ] && [ "$iy" -lt 10 ]; ver $? "la tira está en la barra de menú: $ix,$iy ${iw}x$ih"
[ -z "$(marco)" ]; ver $? 'sin el widget flotante'
raton tocar $((ix+iw/2)) $((iy+ih/2)); sleep 2; [ -n "$(marco)" ]; ver $? 'tocarla abre el detalle'; foto 05-barra-detalle

escena 06-ajustes ok "{$base,\"rincon\":\"arriba-izquierda\"}" si no --ajustes
raton marcos "Uso IA" | awk '$4 == 500 {e=1} END {exit !e}'; ver $? 'abre los ajustes'
read -r ax ay aw ah <<<"$(raton marcos "Uso IA" | awk '$4 == 500 {print $2,$3,$4,$5; exit}')"
raton bajar $((ax+20)) $((ay+ah/2)); sleep 1; raton tocar $((ax+aw-41)) $((ay+ah-42)); sleep 4; foto 06b-abrir-al-iniciar
sudo -n sfltool dumpbtm 2>/dev/null | grep -i -B8 -A3 'uso-ia' | grep -iE 'disposition' | sort -u | tee "$tmp/btm"; grep -q '\[enabled' "$tmp/btm"; ver $? 'queda para abrirse al iniciar sesión'
raton tocar $((ax+aw-90)) $((ay+ah-118)); sleep 2; foto 06c-en-espanol; grep -q '"idioma":"es"' "$datos/config.json"; ver $? 'se pasa a español desde los ajustes'

escena 03b-menu-en-espanol ok "{$base,\"idioma\":\"es\"}"; read -r x y w h <<<"$(marco)"; raton derecho $((x+60)) $((y+70)); sleep 1; foto 03b-menu-en-espanol; escape
escena 07-sin-conectar ok "{$base}" no
registro | grep -q SinConectar; ver $? 'sin conectar'
read -r x y w h <<<"$(marco)"; raton tocar $((x+60)) $((y+h-30)); hasta 40 pgrep -f 'auth login --claudeai'; r=$?; sleep 3; foto 07b-tocar-conectar; [ $r = 0 ] || diagnostico; ver $r 'Conectar abre el ingreso oficial de Claude en la Terminal'
pkill -f 'auth login --claudeai'; sleep 3; pkill -x Safari; pkill -x Terminal; pkill -f 'Google Chrome'
escena 08-sesion-vencida 401 "{$base,\"tuvoClaude\":true}"; registro | grep -q Vencido; ver $? 'sesión vencida'
escena 09-sin-dato 429 "{$base}"; registro | grep -q NoDisponible; ver $? 'el proveedor no da el dato'
! grep -q usado "$datos/ultimo-dato.json" 2>/dev/null; ver $? 'no inventa porcentajes'

cerrar; rm -rf "$datos"; mkdir -p "$datos"; f() { date -u -v"$1" +%Y-%m-%dT%H:%M:%SZ; }
printf '{"claude":{"plan":"Pro","tomado":"%s","medidores":[{"id":"session","nombre":"Sesión de 5 horas","corto":"5 h","nombreEn":"5-hour session","cortoEn":"5 h","usado":72,"reinicio":"%s"},{"id":"weekly_all","nombre":"Semana","corto":"Sem","nombreEn":"Week","cortoEn":"Wk","usado":93,"reinicio":"%s"}]},"codex":null}' "$(f -50M)" "$(f -5M)" "$(f +30H)" > "$datos/ultimo-dato.json"
escena 10-dato-viejo 429 "{$base}" si si; grep -q '"usado":93' "$datos/ultimo-dato.json"; ver $? 'conserva el último dato, marcado como viejo'
# Se le corta la conexión solo con el servidor de Claude, para no dejar sin red a la Mac de prueba.
{ dig +short A api.anthropic.com; dig +short AAAA api.anthropic.com; } | grep -E '^[0-9a-f.:]+$' | sort -u > "$tmp/ips"; echo "  cortando $(wc -l < "$tmp/ips") direcciones"
awk '{print "block return out quick proto tcp from any to " $1}' "$tmp/ips" > "$tmp/pf"; sudo pfctl -q -E -f "$tmp/pf" 2>/dev/null; proxy=
seg=110 escena 10b-sin-internet ok "{$base,\"fondo\":0.76}"; registro; registro | grep -q SinInternet; ver $? 'sin internet'
sudo pfctl -q -F rules 2>/dev/null; sudo pfctl -q -d 2>/dev/null; proxy=http://127.0.0.1:
seg=110 escena 11-gpt-sin-conectar ok '{"gpt":true,"escala":1.25}'; sleep 4; registro; registro | grep -q 'Codex: SinConectar'; ver $? 'habla con el Codex oficial'

echo "== sin Claude Code"
c="$(command -v claude)"; mv "$c" "$c.x"; proxy=
seg=110 escena 12-falta-claude-code ok "{$base}" no; registro | grep -q NoInstalado; ver $? 'avisa que falta Claude Code'
read -r x y w h <<<"$(marco)"; raton tocar $((x+60)) $((y+h-30)); sleep 6; foto 13-instalar-pregunta; raton marcos "Uso IA" | sed 's/^/    ventana /'
[ "$(raton marcos "Uso IA" | wc -l)" -ge 2 ] || diagnostico
osascript -e 'tell application "System Events" to keystroke return'
for _ in $(seq 1 45); do sleep 2; [ -x "$HOME/.local/bin/claude" ] && break; done; sleep 10; foto 14-instalador-oficial
[ -x "$HOME/.local/bin/claude" ]; ver $? 'el botón Instalar baja el Claude Code oficial'
registro | grep -q SinConectar; ver $? 'y el widget lo encuentra solo, sin reiniciar'
mv "$c.x" "$c"; pkill -x Terminal

echo "== primera apertura de una descarga (lo que ve quien la baja)"
cerrar; kill "$srv" 2>/dev/null; rm -rf "$datos"
spctl --status | sed 's/^/  protección: /'; sudo -n spctl --global-enable 2>&1 | sed 's/^/  /'
xattr -w com.apple.quarantine "0083;$(printf %x "$(date +%s)");Safari;$(uuidgen)" "$app"
spctl --assess --type execute -vv "$app" 2>&1 | sed 's/^/  /'
open -a "$app" >/dev/null 2>&1 & sleep 12; foto 15-aviso-de-apple
[ -z "$(marco)" ]; ver $? 'macOS la frena hasta que la persona la autorice'
pkill -x open; cerrar
echo "FALLAS: $fallas"; exit $fallas
