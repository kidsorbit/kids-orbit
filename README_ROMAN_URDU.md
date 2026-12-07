# Kids Orbit — Flutter App Preview

Kids Orbit ek family-safety app ka Flutter prototype hai. Is project mein Parent aur Child setup ke separate entry screens aur parent dashboard ka UI maujood hai.

## Abhi project mein kya bana hai
- Parent dashboard with Home, Devices, Activity aur Settings tabs
- Camera, Microphone aur Screen Share ke live-tool tiles
- Location, Notifications, App Activity, Ring Device, File Sharing aur Safety Rules ke feature cards
- Feature cards par tap karne se permission/feature explanation
- Child-device setup screen with permission explanations and acknowledgement checkbox
- Privacy notice: sensitive access visible aur authorized hona chahiye
- APK workflow manual-only hai; normal code commits APK build trigger nahi karte

## Abhi real service ke taur par kya kaam nahi karta
- Parent/child sign-in and account recovery
- Secure internet-based pairing, QR code, expiring pairing token
- Cloud backend, database, device registration and encrypted messaging
- Live location, notifications, file transfer, remote ring
- Screen sharing, camera or microphone streaming
- App usage reporting, family schedules and device restrictions
- Automated tests, release signing and physical-device QA

Dashboard par dikhne wale features abhi UI placeholders hain. Inhein live ya connected samajhna durust nahi hoga.

## Agla development sequence
1. Firebase project and secure authentication configuration
2. Parent/child device registration with one-time QR/pairing code
3. Firestore security rules and device ownership checks
4. Android permission onboarding and consent records
5. Location and notification sharing
6. User-approved screen sharing, camera/microphone sessions and visible stop controls
7. File picker transfer, ring alert and activity log
8. Android testing, release signing and Play Store preparation

Firebase project credentials/configuration owner ke account se provide/configure karna zaroori hoga. Credentials ko public GitHub repository mein commit na karein.

## Build
Flutter SDK installed environment mein:

```bash
cd flutter_app
flutter pub get
flutter build apk --debug
```

GitHub Actions ka Android APK workflow sirf manual dispatch par chalta hai. Final approval se pehle APK build nahi karna.

## Privacy and Android requirements
Child device par monitoring ki wazeh notice, required Android permissions aur user-controlled approvals honge. Camera, microphone aur screen capture ke liye Android ke system prompts/visible indicators ka ehtiram hoga. Covert monitoring, hidden camera/microphone access, ya Android permission bypass is project ka hissa nahi hain.

Yeh abhi Play Store-ready ya fully working parental-control product nahi hai.
