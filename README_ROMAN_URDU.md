# Kids Orbit — Starter Project

Yeh Flutter ka starter prototype hai. Is mein Parent Dashboard aur Child Setup ki basic screens hain.

## Build
Flutter SDK install hone ke baad:

```bash
cd flutter_app
flutter pub get
flutter build apk --debug
```

Codemagic workflow `codemagic.yaml` Android debug APK banane ke liye diya gaya hai.

## Abhi kya kaam nahi karta
- Parent/child account authentication
- Internet-based secure pairing ya QR pairing
- Live location, notifications, file transfer
- Screen sharing, camera, microphone ya remote ring
- Production backend, database, encryption and device testing

Yeh features abhi implement nahi hue. Is repository ko working parental-control product ya Play Store-ready app na samjhein.

## Privacy and Android requirements
App ko transparent aur policy-compliant banana zaroori hai. Child device par monitoring ki wazeh notice, required Android permissions aur user-controlled approvals honge. Covert monitoring, hidden camera/microphone access, ya Android permission bypass is project ka hissa nahi hain.
