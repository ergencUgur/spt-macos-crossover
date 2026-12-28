#!/bin/bash
#
# spt-mac.sh - run SPT 5.x (Single Player Tarkov) on macOS with CrossOver
#              SPT 5.x'i macOS'te CrossOver ile calistirir
#
# Works with the bash 3.2 that ships with macOS. Never deletes files.

set -u

DOTNET_CHANNEL="10.0"
SDK_DIR="$HOME/.dotnet-sdk10"
X64_DIR="$HOME/.dotnet-x64"
BOTTLES="${CX_BOTTLE_PATH:-$HOME/Library/Application Support/CrossOver/Bottles}"
FONT_SRC="${SPT_MAC_FONT_SRC:-/System/Library/Fonts/Supplemental}"
LAUNCHER_REPO="https://github.com/SP-Tushonka/launcher"

BOTTLE=""
SPT_DIR=""
VERSION=""
WARNINGS=0

case "${SPT_MAC_LANG:-${LC_ALL:-${LC_MESSAGES:-${LANG:-en}}}}" in
  tr*) UI="tr" ;;
  *)   UI="en" ;;
esac

# m "English" "Turkish"
m()    { if [ "$UI" = tr ]; then printf '%s\n' "$2"; else printf '%s\n' "$1"; fi; }
ok()   { printf '  OK: '; m "$1" "$2"; }
warn() { WARNINGS=$((WARNINGS + 1)); m "  WARNING: $1" "  UYARI: $2"; }
die()  { echo; m "STOPPED: $1" "DURDU: $2"; exit 1; }

usage() {
  m "Usage:
  bash spt-mac.sh setup  [options]   Apply the fixes. Run again after every SPT update.
  bash spt-mac.sh server [options]   Start the SPT server.

Options:
  --spt-dir PATH    Folder that contains EscapeFromTarkov.exe and SPT_Runtime
  --bottle NAME     CrossOver bottle name
  --version X.Y.Z   SPT version, if it cannot be detected
  --lang en|tr      Message language" \
  "Kullanim:
  bash spt-mac.sh setup  [secenekler]   Duzeltmeleri uygular. Her SPT guncellemesinden sonra tekrar calistirin.
  bash spt-mac.sh server [secenekler]   SPT sunucusunu baslatir.

Secenekler:
  --spt-dir YOL     EscapeFromTarkov.exe ve SPT_Runtime'in bulundugu klasor
  --bottle AD       CrossOver sisesinin adi
  --version X.Y.Z   SPT surumu (otomatik bulunamazsa)
  --lang en|tr      Mesaj dili"
}

find_spt() {
  if [ -z "$SPT_DIR" ]; then
    local root="$BOTTLES" found count
    [ -n "$BOTTLE" ] && root="$BOTTLES/$BOTTLE"
    [ -d "$root" ] || die "Bottle folder not found: $root. Use --spt-dir and --bottle." \
                          "Sise klasoru bulunamadi: $root. --spt-dir ve --bottle kullanin."
    found=$(find "$root" -maxdepth 9 -type f -path '*/SPT_Runtime/SPT.Launcher.exe' 2>/dev/null)
    count=$(printf '%s' "$found" | grep -c .)
    [ "$count" -eq 0 ] && die "No SPT install found in $root. Use --spt-dir." \
                              "$root icinde SPT bulunamadi. --spt-dir kullanin."
    if [ "$count" -gt 1 ]; then
      printf '%s\n' "$found"
      die "More than one SPT install found. Choose one with --spt-dir." \
          "Birden fazla SPT kurulumu bulundu. --spt-dir ile birini secin."
    fi
    SPT_DIR="${found%/SPT_Runtime/SPT.Launcher.exe}"
  fi
  SPT_DIR="${SPT_DIR%/}"
  RUNTIME="$SPT_DIR/SPT_Runtime"
  [ -d "$RUNTIME" ] || die "SPT_Runtime not found in: $SPT_DIR" "SPT_Runtime bulunamadi: $SPT_DIR"

  if [ -z "$BOTTLE" ]; then
    case "$SPT_DIR" in
      "$BOTTLES"/*) BOTTLE="${SPT_DIR#"$BOTTLES"/}"; BOTTLE="${BOTTLE%%/*}" ;;
    esac
  fi
}

detect_version() {
  if [ -z "$VERSION" ]; then
    VERSION=$(cat "$RUNTIME/SPT.Server.Linux.deps.json" "$RUNTIME/SPT.Server.deps.json" 2>/dev/null \
      | grep -oE '"(SPT\.Server(\.Linux)?|SPTarkov\.Server\.Core)/[0-9]+\.[0-9]+\.[0-9]+' \
      | head -1 | sed 's#.*/##')
  fi
  printf '%s' "$VERSION" | grep -qE '^[0-9]+\.[0-9]+\.[0-9]+$' \
    || die "SPT version not detected. Pass it, for example: --version 5.0.1" \
           "SPT surumu bulunamadi. Surumu yazin, ornek: --version 5.0.1"
}

check_rosetta() {
  [ "$(uname -m)" = arm64 ] || return 0
  arch -x86_64 /usr/bin/true 2>/dev/null \
    || die "Rosetta is missing. Install it with: softwareupdate --install-rosetta" \
           "Rosetta kurulu degil. Kurmak icin: softwareupdate --install-rosetta"
}

install_dotnet() {
  if [ -x "$SDK_DIR/dotnet" ] && [ -x "$X64_DIR/dotnet" ]; then return 0; fi
  curl -fsSL https://dot.net/v1/dotnet-install.sh -o "$TMP_DIR/dotnet-install.sh" \
    || die "Could not download the .NET installer." ".NET kurucusu indirilemedi."
  if [ ! -x "$SDK_DIR/dotnet" ]; then
    bash "$TMP_DIR/dotnet-install.sh" --channel "$DOTNET_CHANNEL" --install-dir "$SDK_DIR" --no-path \
      || die "Could not install the .NET SDK." ".NET SDK kurulamadi."
  fi
  if [ ! -x "$X64_DIR/dotnet" ]; then
    bash "$TMP_DIR/dotnet-install.sh" --channel "$DOTNET_CHANNEL" --runtime aspnetcore --architecture x64 \
      --install-dir "$X64_DIR" --no-path \
      || die "Could not install the x64 .NET runtime." "x64 .NET kurulamadi."
  fi
}

# replace FILE OLD NEW - literal replacement; fails if OLD is not in FILE exactly once
replace() {
  OLD="$2" NEW="$3" perl -0777 -pe \
    'BEGIN { $n = 0 } $n += s/\Q$ENV{OLD}\E/$ENV{NEW}/g; END { $? = 1 if $n != 1 }' \
    "$1" > "$TMP_DIR/patched" || return 1
  cat "$TMP_DIR/patched" > "$1"
}

build_launcher() {
  local src="$TMP_DIR/launcher" guard helper new backup
  curl -fsSL "$LAUNCHER_REPO/archive/refs/tags/$VERSION.tar.gz" -o "$TMP_DIR/launcher.tgz" \
    || die "Could not download the launcher source for $VERSION." "Launcher $VERSION kaynagi indirilemedi."
  mkdir "$src" && tar xzf "$TMP_DIR/launcher.tgz" -C "$src" --strip-components 1 \
    || die "Could not unpack the launcher source." "Launcher kaynagi acilamadi."

  # Fix 1: under Wine the single-instance check always answers "already running".
  guard="$src/SPTushonka.Core/Helpers/SingleInstanceGuard.cs"
  replace "$guard" 'WaitOne(0, false)' 'WaitOne(3000, false)' 2>/dev/null \
    || die "The launcher source changed (single-instance check). Your launcher was not modified." \
           "Launcher kaynagi degismis (tek kopya kontrolu). Launcher'iniza dokunulmadi."

  # Fix 2 (5.0.1+): Wine reports its own version.dll instead of the one in the game folder.
  helper="$src/SPTushonka.Core/Helpers/GameHelper.cs"
  if grep -q 'LoaderIsInstalled' "$helper" 2>/dev/null; then
    replace "$helper" 'if (product != LoaderProductName)' \
                      'if (product != LoaderProductName && product != "Wine")' \
      || die "The launcher source changed (version.dll check). Your launcher was not modified." \
             "Launcher kaynagi degismis (version.dll kontrolu). Launcher'iniza dokunulmadi."
    # The launcher can no longer tell, so check the real file here.
    if [ ! -f "$SPT_DIR/version.dll" ] \
       || ! perl -0777 -ne 's/\0//g; exit(/Single Player Tushonka/ ? 0 : 1)' "$SPT_DIR/version.dll"; then
      warn "version.dll in the game folder is not the SPT loader. Copy it from the SPT package." \
           "Oyun klasorundeki version.dll SPT'ye ait degil. SPT paketindekini kopyalayin."
    fi
  fi

  ( cd "$src" && "$SDK_DIR/dotnet" publish SPTushonka.Launcher/SPTushonka.Launcher.csproj -c Release \
      --self-contained false --framework "net$DOTNET_CHANNEL" --runtime win-x64 \
      -p:PublishSingleFile=true "-p:SptVersion=$VERSION" ) > "$TMP_DIR/build.log" 2>&1
  new="$src/Build/SPT.Launcher.exe"
  if [ ! -s "$new" ]; then
    tail -n 25 "$TMP_DIR/build.log"
    die "The launcher did not build. Full log: $TMP_DIR/build.log" \
        "Launcher derlenemedi. Tam log: $TMP_DIR/build.log"
  fi

  backup="$RUNTIME/SPT.Launcher.original-$VERSION.exe"
  if [ ! -e "$backup" ]; then
    cp "$RUNTIME/SPT.Launcher.exe" "$backup" || die "Could not back up the launcher." "Launcher yedeklenemedi."
  fi
  cp "$new" "$RUNTIME/SPT.Launcher.exe" \
    || die "Could not replace the launcher. Close it and try again." \
           "Launcher degistirilemedi. Aciksa kapatip tekrar deneyin."
}

add_server_library() {
  local v dylib="libargon2_sharp_core.dylib"
  v=$(grep -oE '"Argon2Sharp/[0-9]+(\.[0-9]+)+' "$RUNTIME/SPT.Server.Linux.deps.json" 2>/dev/null \
      | head -1 | sed 's#.*/##')
  if [ -z "$v" ]; then
    warn "SPT.Server.Linux or its Argon2Sharp dependency was not found." \
         "SPT.Server.Linux veya Argon2Sharp bagimliligi bulunamadi."
  elif curl -fsSL "https://www.nuget.org/api/v2/package/Argon2Sharp/$v" -o "$TMP_DIR/argon.zip" \
       && mkdir "$TMP_DIR/argon" \
       && unzip -q -j -o "$TMP_DIR/argon.zip" '*osx-x64*' -d "$TMP_DIR/argon" \
       && [ -s "$TMP_DIR/argon/$dylib" ] \
       && cp "$TMP_DIR/argon/$dylib" "$RUNTIME/"; then
    ok "$dylib ($v)" "$dylib ($v)"
  else
    warn "Could not add $dylib. The server may not start on this Mac." \
         "$dylib eklenemedi. Sunucu bu Mac'te acilmayabilir."
  fi
}

set_overrides() {
  local wine="" base p dll key='HKCU\Software\Wine\AppDefaults\EscapeFromTarkov.exe\DllOverrides'
  for base in "$HOME/Applications" /Applications; do
    p="$base/CrossOver.app/Contents/SharedSupport/CrossOver/bin/wine"
    if [ -x "$p" ]; then wine="$p"; break; fi
  done
  if [ -z "$wine" ] || [ -z "$BOTTLE" ]; then
    warn "CrossOver or the bottle was not found, so the DLL overrides were not set. Try --bottle." \
         "CrossOver veya sise bulunamadi, DLL ayarlari yazilmadi. --bottle deneyin."
    return
  fi
  for dll in winhttp version; do
    if "$wine" --bottle "$BOTTLE" reg add "$key" /v "$dll" /d native,builtin /f >/dev/null 2>&1; then
      ok "$dll = native,builtin" "$dll = native,builtin"
    else
      warn "Could not set the $dll override." "$dll ayari yazilamadi."
    fi
  done
}

# copy_font SOURCE TARGET
copy_font() {
  [ -e "$FONTS/$2" ] || cp "$FONT_SRC/$1" "$FONTS/$2" 2>/dev/null
}

add_fonts() {
  FONTS="$BOTTLES/$BOTTLE/drive_c/windows/Fonts"
  if [ -z "$BOTTLE" ] || [ ! -d "$BOTTLES/$BOTTLE/drive_c" ]; then
    warn "Bottle not found, fonts were not copied." "Sise bulunamadi, yazi tipleri kopyalanmadi."
    return
  fi
  mkdir -p "$FONTS"
  if copy_font "Arial.ttf" arial.ttf && copy_font "Arial Bold.ttf" arialbd.ttf \
     && copy_font "Arial Italic.ttf" ariali.ttf && copy_font "Arial Bold Italic.ttf" arialbi.ttf; then
    ok "Arial" "Arial"
  else
    warn "Could not copy Arial. Mod menus may have no text." \
         "Arial kopyalanamadi. Mod menulerinde yazi cikmayabilir."
  fi
}

cmd_setup() {
  TMP_DIR=$(mktemp -d) || die "Could not create a temporary folder." "Gecici klasor acilamadi."
  find_spt
  [ -f "$RUNTIME/SPT.Launcher.exe" ] || die "SPT.Launcher.exe not found in $RUNTIME" \
                                            "SPT.Launcher.exe bulunamadi: $RUNTIME"
  detect_version
  m "SPT $VERSION | bottle: ${BOTTLE:-?} | $SPT_DIR" "SPT $VERSION | sise: ${BOTTLE:-?} | $SPT_DIR"

  m "1/5 .NET" "1/5 .NET"
  check_rosetta
  install_dotnet
  ok ".NET is ready" ".NET hazir"

  m "2/5 Launcher (can take a few minutes)" "2/5 Launcher (birkac dakika surebilir)"
  build_launcher
  ok "launcher patched, original kept as SPT.Launcher.original-$VERSION.exe" \
     "launcher duzeltildi, orijinali: SPT.Launcher.original-$VERSION.exe"

  m "3/5 Server library" "3/5 Sunucu kutuphanesi"
  add_server_library

  m "4/5 CrossOver DLL overrides" "4/5 CrossOver DLL ayarlari"
  set_overrides

  m "5/5 Fonts" "5/5 Yazi tipleri"
  add_fonts

  echo
  if [ "$WARNINGS" -gt 0 ]; then
    m "DONE, with $WARNINGS warning(s). Read them above." "BITTI, $WARNINGS uyari var. Yukaridan okuyun."
  else
    m "DONE." "BITTI."
  fi
  m "Next: quit everything in the bottle, run 'bash spt-mac.sh server', then open SPT.Launcher in CrossOver." \
    "Simdi: sisedeki uygulamalardan cikin, 'bash spt-mac.sh server' calistirin, sonra CrossOver'da SPT.Launcher'i acin."
}

cmd_server() {
  find_spt
  [ -x "$X64_DIR/dotnet" ] || die "x64 .NET is missing. Run 'bash spt-mac.sh setup' first." \
                                  "x64 .NET yok. Once 'bash spt-mac.sh setup' calistirin."
  [ -f "$RUNTIME/SPT.Server.Linux.dll" ] || die "SPT.Server.Linux.dll not found in $RUNTIME" \
                                                "SPT.Server.Linux.dll bulunamadi: $RUNTIME"
  m "Starting the server. Keep this window open; press Ctrl+C to stop." \
    "Sunucu baslatiliyor. Bu pencereyi acik tutun; durdurmak icin Ctrl+C."
  cd "$RUNTIME" || exit 1
  exec "$X64_DIR/dotnet" SPT.Server.Linux.dll
}

COMMAND="${1:-help}"
[ $# -gt 0 ] && shift
while [ $# -gt 0 ]; do
  case "$1" in
    --spt-dir|--bottle|--version|--lang)
      [ $# -ge 2 ] || die "$1 needs a value." "$1 icin bir deger yazin."
      case "$1" in
        --spt-dir) SPT_DIR="$2" ;;
        --bottle)  BOTTLE="$2" ;;
        --version) VERSION="$2" ;;
        --lang)    UI="$2" ;;
      esac
      shift 2 ;;
    *) usage; die "Unknown option: $1" "Bilinmeyen secenek: $1" ;;
  esac
done

case "$COMMAND" in
  setup)          cmd_setup ;;
  server)         cmd_server ;;
  help|-h|--help) usage ;;
  *)              usage; die "Unknown command: $COMMAND" "Bilinmeyen komut: $COMMAND" ;;
esac
