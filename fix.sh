#!/bin/sh
# Swap D3DMetal 3.0 for D3DMetal 4 (Game Porting Toolkit 4) so MIO: Memories in Orbit
# sees shader model 6.6 under CrossOver / NotProton.
#
#   ./fix.sh status  [apple_gptk_dir]   show the D3DMetal version in each target
#   ./fix.sh apply   [apple_gptk_dir]   back up the bundled D3DMetal, copy in GPTK 4
#   ./fix.sh revert  [apple_gptk_dir]   restore the backup
#
# Without a directory it acts on every NotProton runner and on /Applications/CrossOver.app.
set -eu

cmd=${1:-status}
BAK=d3dm-stock

targets() {
  if [ -n "${1:-}" ]; then printf '%s\n' "$1"; return; fi
  for d in "$HOME/Library/Application Support/notproton/runners/"*/CrossOver/lib64/apple_gptk \
           /Applications/CrossOver*.app/Contents/SharedSupport/CrossOver/lib64/apple_gptk; do
    [ -d "$d" ] && printf '%s\n' "$d"
  done
}

version() {
  plutil -extract CFBundleShortVersionString raw \
    "$1/external/D3DMetal.framework/Resources/Info.plist" 2>/dev/null || echo "?"
}

gptk_lib() {
  for v in /Volumes/Evaluation\ environment\ for\ Windows\ games*/redist/lib; do
    [ -d "$v/external/D3DMetal.framework" ] && { printf '%s\n' "$v"; return; }
  done
  echo "GPTK not mounted. Open Game_Porting_Toolkit_4.x.dmg, then the" >&2
  echo "'Evaluation environment for Windows games' disk image inside it." >&2
  exit 1
}

case $cmd in
  status|apply|revert) ;;
  *) sed -n '2,9p' "$0"; exit 2 ;;
esac

[ "$cmd" = apply ] && SRC=$(gptk_lib) && echo "GPTK: $SRC ($(version "$SRC"))"

targets "${2:-}" | while IFS= read -r t; do
  case $cmd in
    status)
      echo "$t: D3DMetal $(version "$t")$([ -d "$t/external.$BAK" ] && echo ', stock backup present')" ;;
    apply)
      if [ "$(version "$t")" = "$(version "$SRC")" ]; then echo "$t: already $(version "$t")"; continue; fi
      if [ ! -d "$t/external.$BAK" ]; then
        mv "$t/external" "$t/external.$BAK" && mv "$t/wine" "$t/wine.$BAK" || {
          echo "$t: cannot write here. For CrossOver.app, give your terminal" >&2
          echo "  System Settings > Privacy & Security > App Management, then relaunch it." >&2
          continue; }
      else
        rm -rf "$t/external" "$t/wine"
      fi
      ditto "$SRC/" "$t/"   # ditto keeps the x86_64-unix/*.so symlinks
      echo "$t: now D3DMetal $(version "$t")" ;;
    revert)
      [ -d "$t/external.$BAK" ] || { echo "$t: no backup, skipped"; continue; }
      rm -rf "$t/external" "$t/wine"
      mv "$t/external.$BAK" "$t/external" && mv "$t/wine.$BAK" "$t/wine"
      echo "$t: restored D3DMetal $(version "$t")" ;;
  esac
done
