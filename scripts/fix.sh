#!/bin/sh
# Swap D3DMetal 3.0 for D3DMetal 4 (Game Porting Toolkit 4) so MIO: Memories in Orbit
# sees shader model 6.6 under CrossOver / NotProton.
#
#   ./scripts/fix.sh status  [apple_gptk_dir]   show the D3DMetal version in each target
#   ./scripts/fix.sh apply   [apple_gptk_dir]   back up the bundled D3DMetal, copy in GPTK 4
#   ./scripts/fix.sh revert  [apple_gptk_dir]   restore the backup
#
# Without a directory it acts on every NotProton runner and on /Applications/CrossOver.app.
#
# Optional, only if ink outlines are missing on High (reported on M1-generation GPUs):
#   ./scripts/fix.sh no-atomics [mio.exe]   1-byte patch: never enable the 64-bit-atomics shaders
#   ./scripts/fix.sh atomics    [mio.exe]   undo it (Steam "Verify integrity" also undoes it)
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

# The jump after MIO's "all required int64 capabilities are set" check: 74 = je (stock), EB = jmp (skip).
# Located by byte pattern, so a different game build is refused instead of corrupted.
atomics_patch() {  # $1 = from byte, $2 = to byte, $3 = mio.exe
  [ -f "$3" ] || { echo "$3: not found (pass the path to mio.exe)" >&2; exit 1; }
  perl -e '
    my ($from, $to, $f) = (chr(hex $ARGV[0]), chr(hex $ARGV[1]), $ARGV[2]);
    open my $fh, "+<:raw", $f or die "$f: $!\n"; local $/; my $b = <$fh>;
    my $pre = "\x40\x84\xed"; my $post = "\x61\x45\x84\xf6\x74\x5c\x41\x80\xf7\x01\x75";
    if (index($b, $pre.$to.$post) >= 0) { print "$f: already done\n"; exit 0 }
    my $i = index($b, $pre.$from.$post);
    die "$f: code not found, unsupported MIO build\n" if $i < 0 || index($b, $pre.$from.$post, $i + 1) >= 0;
    seek $fh, $i + 3, 0; print $fh $to; close $fh; printf "%s: patched byte at 0x%x\n", $f, $i + 3;
  ' "$1" "$2" "$3"
}

MIO_EXE="$HOME/Library/Application Support/Steam/steamapps/common/MIO/mio.exe"
case $cmd in
  no-atomics) atomics_patch 74 eb "${2:-$MIO_EXE}"; exit ;;
  atomics)    atomics_patch eb 74 "${2:-$MIO_EXE}"; exit ;;
esac

case $cmd in
  status|apply|revert) ;;
  *) sed -n '2,13p' "$0"; exit 2 ;;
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
