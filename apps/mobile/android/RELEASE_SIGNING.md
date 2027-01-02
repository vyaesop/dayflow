# Android release signing

Release builds are signed with the key described in `android/key.properties`.
When that file is missing (or incomplete) Gradle falls back to the **debug**
key and prints a loud warning — the build still runs on a device, but Google
Play rejects it. Neither the keystore nor `key.properties` is ever committed
(both are in `.gitignore`).

## 1. Create the upload keystore (once)

Use the `keytool` that ships with the JDK (Android Studio bundles one under
`jbr/bin`). Keep the keystore **outside** the repository:

```bash
keytool -genkeypair -v \
  -keystore ~/keys/dayflow-upload.jks \
  -storetype JKS -keyalg RSA -keysize 2048 -validity 10000 \
  -alias upload
```

Use Play App Signing: this is the *upload* key. Google holds the app signing
key, so a lost upload key can be reset through Play Console support rather
than orphaning the app. Store the keystore and both passwords in your password
manager; back the `.jks` file up somewhere other than this machine.

## 2. Point Gradle at it

Create `apps/mobile/android/key.properties`:

```properties
storePassword=<keystore password>
keyPassword=<key password>
keyAlias=upload
# Absolute, or relative to apps/mobile/android/app
storeFile=/home/you/keys/dayflow-upload.jks
```

On Windows use forward slashes (`C:/Users/you/keys/dayflow-upload.jks`).

## 3. Build

```bash
cd apps/mobile
flutter build appbundle --release --dart-define=API_BASE_URL=https://api.example.com \
  --dart-define=SENTRY_DSN=https://<key>@<org>.ingest.sentry.io/<project>   # optional
```

The debug-key warning banner is printed by Gradle; `flutter build` hides
Gradle's log output unless you pass `-v` (or run `./gradlew assembleRelease`
in `android/`). Either way, verify the signer before uploading:

```bash
keytool -printcert -jarfile build/app/outputs/bundle/release/app-release.aab
```

## CI

In CI, store the keystore as a base64 secret, decode it to a temp path, and
write `key.properties` from secrets before `flutter build`, e.g.:

```bash
echo "$ANDROID_KEYSTORE_B64" | base64 -d > "$RUNNER_TEMP/upload.jks"
cat > apps/mobile/android/key.properties <<EOF
storeFile=$RUNNER_TEMP/upload.jks
storePassword=$ANDROID_KEYSTORE_PASSWORD
keyAlias=upload
keyPassword=$ANDROID_KEY_PASSWORD
EOF
```
