#!/bin/bash
# Kopfkapital auf ein per Kabel verbundenes iPhone bauen und installieren – mit einer normalen Apple-ID,
# ohne kostenpflichtiges Entwicklerprogramm.
#
# Voraussetzungen (einmalig):
#   • Mac mit Xcode 15 oder neuer (Mac App Store), Xcode einmal geöffnet
#   • Xcode → Einstellungen → Accounts → „+“ → mit der Apple-ID angemeldet
#   • iPhone per Kabel verbunden, entsperrt, „Diesem Computer vertrauen“ bestätigt
#   • auf dem iPhone: Einstellungen → Datenschutz & Sicherheit → Entwicklermodus → an
#
# Aufruf:   cd ios && ./install-iphone.sh
# Optional: TEAM_ID=ABCDE12345     Team selbst wählen (sonst wird das persönliche Team aus Xcode genommen)
#           BUNDLE_ID=de.ich.kk    andere Bundle-ID, falls Apple die vorgegebene ablehnt
#           DEVICE="iPhone von …"  bestimmtes iPhone, wenn mehrere verbunden sind
#           CONFIG=Debug           Debug statt Release bauen
#
# Mit der kostenlosen Apple-ID läuft die App 7 Tage. Danach das Skript einfach erneut starten –
# der Lernfortschritt bleibt erhalten.

set -euo pipefail
cd "$(dirname "$0")"

BUNDLE_ID=${BUNDLE_ID:-de.kopfkapital.app.k7q2}
CONFIG=${CONFIG:-Release}

step() { printf '\n\033[1m%s\033[0m\n' "$*"; }
fail() {
    printf '\n\033[31mFehler:\033[0m %s\n' "$1" >&2
    shift
    for line in "$@"; do printf '  %s\n' "$line" >&2; done
    exit 1
}

# --- 0. Xcode prüfen ------------------------------------------------------------------------------
[ "$(uname)" = "Darwin" ] || fail "Dieses Skript läuft nur auf einem Mac."
command -v xcodebuild >/dev/null 2>&1 || fail "Xcode fehlt." "Bitte Xcode aus dem Mac App Store installieren und einmal öffnen."
if [ "$(xcode-select -p 2>/dev/null)" = "/Library/Developer/CommandLineTools" ]; then
    fail "Es sind nur die Command Line Tools ausgewählt, nicht Xcode." "Bitte ausführen: sudo xcode-select -s /Applications/Xcode.app"
fi
XCODE_VERSION=$(xcodebuild -version 2>/dev/null | head -1 || true)
[ -n "$XCODE_VERSION" ] || fail "Xcode ist noch nicht fertig eingerichtet." \
    "Xcode einmal öffnen, die Lizenz bestätigen und die Komponenten installieren lassen" \
    "(oder im Terminal: sudo xcodebuild -license accept)."
XCODE_MAJOR=$(echo "$XCODE_VERSION" | awk '{split($2, v, "."); print v[1]}')
[ "${XCODE_MAJOR:-0}" -ge 15 ] || fail "$XCODE_VERSION ist zu alt – nötig ist Xcode 15 oder neuer."
TMP=$(mktemp -d -t kopfkapital)
PY="xcrun python3"
$PY -c 'import json, plistlib' 2>/dev/null || PY="python3"

# --- 1. iPhone finden ------------------------------------------------------------------------------
step "1/4  Suche das iPhone …"
xcrun devicectl list devices --json-output "$TMP/devices.json" >/dev/null 2>&1 \
    || fail "Die Gerätesuche ist fehlgeschlagen (xcrun devicectl)." "Ist Xcode vollständig eingerichtet? Einmal Xcode öffnen und Komponenten installieren lassen."
# Ausgabe: Kennung, UDID, Name, Entwicklermodus, Kopplung (getrennt durch Tabulatoren)
DEV=$($PY - "$TMP/devices.json" "${DEVICE:-}" <<'PY' || true
import json, sys
data = json.load(open(sys.argv[1]))
want = sys.argv[2].strip().lower()
found = []
for d in data.get("result", {}).get("devices", []):
    hw = d.get("hardwareProperties", {})
    props = d.get("deviceProperties", {})
    conn = d.get("connectionProperties", {})
    if hw.get("platform") != "iOS" or hw.get("reality", "physical") != "physical":
        continue
    name = props.get("name", "iPhone")
    if want and want not in (name.lower(), str(hw.get("udid", "")).lower(), str(d.get("identifier", "")).lower()):
        continue
    wired = 0 if conn.get("transportType") == "wired" else 1
    found.append((wired, d.get("identifier", ""), hw.get("udid", ""), name,
                  props.get("developerModeStatus", "unknown"), conn.get("pairingState", "unknown")))
found.sort()
if found:
    print("\t".join(found[0][1:]))
PY
)
[ -n "$DEV" ] || fail "Kein iPhone gefunden." \
    "iPhone per Kabel anschließen und entsperren." \
    "Bei „Diesem Computer vertrauen?“ auf „Vertrauen“ tippen und den Code eingeben."
IFS=$'\t' read -r DEV_ID UDID DEV_NAME DEV_MODE PAIRING <<<"$DEV"
echo "     $DEV_NAME"
[ "$PAIRING" != "unpaired" ] || fail "Das iPhone ist noch nicht mit diesem Mac gekoppelt." \
    "iPhone entsperren und bei „Diesem Computer vertrauen?“ auf „Vertrauen“ tippen."
if [ "$DEV_MODE" = "disabled" ]; then
    fail "Auf dem iPhone ist der Entwicklermodus aus." \
        "iPhone: Einstellungen → Datenschutz & Sicherheit → Entwicklermodus → einschalten." \
        "Das iPhone startet neu; danach „Einschalten“ bestätigen und das Skript erneut starten."
fi

# --- 2. Team (Apple-ID) finden ---------------------------------------------------------------------
step "2/4  Suche dein Team (Apple-ID) in Xcode …"
TEAM=${TEAM_ID:-}
if [ -z "$TEAM" ]; then
    TEAM=$(defaults export com.apple.dt.Xcode - 2>/dev/null | $PY -c '
import plistlib, sys
try:
    d = plistlib.loads(sys.stdin.buffer.read())
except Exception:
    sys.exit(0)
teams = []
for key in ("IDEProvisioningTeamByIdentifier", "IDEProvisioningTeams"):
    for lst in (d.get(key) or {}).values():
        teams += [t for t in (lst or []) if isinstance(t, dict) and t.get("teamID")]
# Das persönliche (kostenlose) Team zuerst
teams.sort(key=lambda t: 0 if t.get("isFreeProvisioningTeam") else 1)
if teams:
    print(teams[0]["teamID"])
' || true)
fi
if [ -z "$TEAM" ]; then
    # Notlösung: Team-Kennung aus einem vorhandenen Entwicklerzertifikat
    TEAM=$(security find-certificate -a -c "Apple Development" -p 2>/dev/null \
        | openssl x509 -noout -subject 2>/dev/null | sed -n 's/.*OU *= *\([A-Z0-9]\{10\}\).*/\1/p' | head -1 || true)
fi
[ -n "$TEAM" ] || fail "In Xcode ist keine Apple-ID angemeldet." \
    "Xcode → Einstellungen → Accounts → „+“ → Apple-ID → mit deiner Apple-ID anmelden." \
    "Danach das Skript erneut starten (oder TEAM_ID=… angeben)."
echo "     Team $TEAM"

# --- 3. Bauen und signieren --------------------------------------------------------------------------
step "3/4  Baue Kopfkapital ($CONFIG) – beim ersten Mal dauert das ein paar Minuten …"
set +e
xcodebuild -project Kopfkapital.xcodeproj -scheme Kopfkapital -configuration "$CONFIG" \
    -destination "id=$UDID" -derivedDataPath build/device \
    -allowProvisioningUpdates -allowProvisioningDeviceRegistration \
    DEVELOPMENT_TEAM="$TEAM" PRODUCT_BUNDLE_IDENTIFIER="$BUNDLE_ID" CODE_SIGN_STYLE=Automatic \
    build >"$TMP/build.log" 2>&1
CODE=$?
set -e
if [ $CODE -ne 0 ] || ! grep -q "BUILD SUCCEEDED" "$TMP/build.log"; then
    grep -E "error:" "$TMP/build.log" | sort -u | head -15 >&2 || true
    if grep -qiE "cannot be registered to your development team|Failed Registering Bundle Identifier" "$TMP/build.log"; then
        fail "Apple hat die Bundle-ID $BUNDLE_ID abgelehnt (schon vergeben)." \
            "Mit eigener Kennung erneut starten, z. B.:  BUNDLE_ID=$BUNDLE_ID.$(whoami | tr -cd 'a-z0-9' | cut -c1-8) ./install-iphone.sh"
    fi
    if grep -qiE "maximum number of apps|limit of .* apps" "$TMP/build.log"; then
        fail "Mit der kostenlosen Apple-ID sind höchstens 3 selbst installierte Apps gleichzeitig erlaubt." \
            "Eine andere selbst installierte App vom iPhone löschen und das Skript erneut starten."
    fi
    if grep -qiE "App ID limit" "$TMP/build.log"; then
        fail "Mit der kostenlosen Apple-ID lassen sich höchstens 10 neue App-Kennungen pro Woche anlegen." \
            "Ein paar Tage warten oder die bisherige BUNDLE_ID weiterverwenden."
    fi
    if grep -qiE "No Account|no accounts|sign in" "$TMP/build.log"; then
        fail "Xcode konnte sich nicht mit deiner Apple-ID anmelden." "Xcode → Einstellungen → Accounts: Apple-ID prüfen bzw. neu anmelden."
    fi
    if grep -qiE "Unable to find a destination|is not installed|not supported by this version|Developer Disk Image|device support" "$TMP/build.log"; then
        fail "Xcode kann für die iOS-Version deines iPhones nicht bauen." \
            "Xcode im Mac App Store aktualisieren bzw. unter Xcode → Einstellungen → Components die iOS-Plattform laden." \
            "Danach Xcode einmal öffnen, das iPhone verbunden lassen und warten, bis „Preparing …“ fertig ist."
    fi
    if grep -qiE "No profiles for|requires a provisioning profile|Provisioning profile .* doesn't" "$TMP/build.log"; then
        fail "Xcode konnte kein Signierprofil anlegen." \
            "Einmal ios/Kopfkapital.xcodeproj in Xcode öffnen → Ziel Kopfkapital → Signing & Capabilities →" \
            "bei Team dein „(Persönliches Team)“ wählen, dann das Skript erneut starten."
    fi
    fail "Bauen fehlgeschlagen." "Vollständiges Protokoll: $TMP/build.log"
fi
APP="build/device/Build/Products/$CONFIG-iphoneos/Kopfkapital.app"
[ -d "$APP" ] || fail "Die fertige App wurde nicht gefunden ($APP)."

# --- 4. Installieren und starten ---------------------------------------------------------------------
step "4/4  Installiere auf „$DEV_NAME“ …"
xcrun devicectl device install app --device "$DEV_ID" "$APP" >"$TMP/install.log" 2>&1 \
    || fail "Installation fehlgeschlagen. Ist das iPhone entsperrt?" "Protokoll: $TMP/install.log"
if xcrun devicectl device process launch --device "$DEV_ID" "$BUNDLE_ID" >"$TMP/launch.log" 2>&1; then
    printf '\n\033[32mFertig – Kopfkapital läuft auf deinem iPhone.\033[0m\n'
else
    printf '\n\033[32mKopfkapital ist installiert.\033[0m\n'
    echo "Beim ersten Mal muss das iPhone deiner Apple-ID noch vertrauen:"
    echo "  Einstellungen → Allgemein → VPN & Geräteverwaltung → deine Apple-ID → „Vertrauen“"
    echo "Danach Kopfkapital über das Symbol auf dem Home-Bildschirm starten."
fi
echo "Hinweis: Mit der kostenlosen Apple-ID läuft die App 7 Tage. Dann dieses Skript erneut starten –"
echo "der Lernfortschritt bleibt erhalten."
