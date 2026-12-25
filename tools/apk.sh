#!/usr/bin/env bash
# Builds build/tandem.apk for Android phones: tools/apk.sh, or tools/apk.sh debug (slower, with script errors in the phone's log)
#
# Everything it needs lies in ../android-tools and nothing is installed into the system: Godot's Android template, a portable Java and Google's
# apksig library (Apache 2.0). Godot insists on an Android SDK, but only uses it to sign and to talk to a phone. So it gets an empty stand-in, exports
# unsigned, and Sign.java signs. Godot runs with a settings folder of its own (APPDATA), your editor settings stay untouched.
# The key (android-tools/key.p12) is for testing: a phone only takes an update signed with the same key, so keep the file. For a store make a real one.
cd "$(dirname "$0")/.." || exit 1
KIND="${1:-release}"
T="$(cd ../android-tools && pwd -W)"
GODOT="${GODOT:-$HOME/Documents/games/Godot_v4.8-stable_mono_win64/Godot_v4.8-stable_mono_win64_console.exe}"
JAVA="$(ls -d "$T"/jre/*/ | head -1)"; JAVA="${JAVA%/}"
A="$T/appdata"; X="$A/Godot/export_templates/4.8.stable.mono"
mkdir -p "$X" "$T/sdk/platforms/android-36" "$T/sdk/cmdline-tools/latest" "$T/sdk/platform-tools" "$T/sdk/build-tools/36.1.0" build
[ -f "$T/templates/android_$KIND.apk" ] || python -I "$T/fetch.py" "android_$KIND.apk" || exit 1
[ -f "$X/android_$KIND.apk" ] || cp "$T/templates/android_$KIND.apk" "$X/"
echo "4.8.stable.mono" > "$X/version.txt"
touch "$T/sdk/platforms/android-36/android.jar" "$T/sdk/platform-tools/adb.exe" "$T/sdk/build-tools/36.1.0/apksigner.bat"
[ -f "$T/key.p12" ] || "$JAVA/bin/keytool" -genkeypair -keystore "$T/key.p12" -storetype PKCS12 -storepass tandem -alias tandem -keyalg RSA -keysize 2048 -validity 10000 -dname "CN=Tandem test key" 2>/dev/null
[ -f "$T/sign/Sign.class" ] || "$JAVA/bin/java" -jar "$T/dl/ecj.jar" -17 -cp "$T/dl/apksig.jar" -d "$T/sign" "$T/sign/Sign.java"
cat > "$A/Godot/editor_settings-4.8.tres" <<S
[gd_resource type="EditorSettings" format=3]

[resource]
export/android/java_sdk_path = "$JAVA"
export/android/android_sdk_path = "$T/sdk"
export/android/debug_keystore = "$T/key.p12"
export/android/debug_keystore_user = "tandem"
export/android/debug_keystore_pass = "tandem"
S
rm -f build/unsigned.apk
APPDATA="$(cygpath -w "$A")" "$GODOT" --headless --path . "--export-$KIND" Android build/unsigned.apk 2>&1 | grep -iE "error|warn|fail" -A2 | head -30
[ -f build/unsigned.apk ] || { echo "export failed"; exit 1; }
"$JAVA/bin/java" -cp "$T/sign;$T/dl/apksig.jar" Sign build/unsigned.apk build/tandem.apk "$T/key.p12" tandem && rm build/unsigned.apk && ls -la build
