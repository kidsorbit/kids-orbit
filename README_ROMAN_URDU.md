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
- Parent account recovery and email verification
- VPS par Parent authentication patch deploy aur real parent-account creation abhi baqi hai
- QR-code pairing (abhi six-digit one-time code flow), pairing ownership isolation
- Cloud backend, database, device registration and encrypted messaging
- Live location, notifications, file transfer, remote ring
- Screen sharing, camera or microphone streaming
- App usage reporting, family schedules and device restrictions
- Automated tests, release signing and physical-device QA

Dashboard par dikhne wale features abhi UI placeholders hain. Inhein live ya connected samajhna durust nahi hoga.

## Agla development sequence
1. VPS par `server/apply_parent_auth.py` ko backup ke saath run karna aur Python syntax/service health verify karna
2. `server/create_parent_account.py` se pehla Parent account banana (Admin Key hidden prompt se; app mein kabhi nahi)
3. Parent login, session expiry, one-time code aur device-list API ko VPS par test karna
4. Device ownership model, account recovery aur email verification
5. Android permission onboarding and consent records
6. User-approved screen sharing, camera/microphone sessions and visible stop controls
7. Location, notifications, file picker transfer, ring alert and activity log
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

## Parent authentication deployment (APK build nahi hoti)

VPS patch files:
- `server/apply_parent_auth.py` — current gateway source ka timestamped backup bana kar parent login/session/pairing endpoints add karta hai. Unexpected source layout par patch apply nahi karta.
- `server/create_parent_account.py` — first Parent account create karta hai. Password aur Admin Key hidden input se liye jate hain; inhein chat ya GitHub par share na karein.

Patch ko run karne se pehle VPS par `/opt/kidorbit-gateway/gateway.py` ka source layout verify karna zaroori hai. Patch apply hone ke baad syntax check aur service health check kiye baghair app login ko working na samjhein. Parent sessions 30 din mein expire hote hain; pairing codes maximum 10 minutes ke liye valid hain.

Note: Current initial implementation single parent account per gateway instance assume karti hai. Multiple family accounts aur strict per-family device ownership abhi implement/test nahi hue.

## Multi-parent registration upgrade (early testing)

Nayi file `server/upgrade_multi_parent.py` single-parent limit ko remove karti hai aur public `POST /v1/parent/register` endpoint add karti hai. Registration attempts per IP 1 ghante mein 5 tak limited hain. Existing parent account aur uske device ownership records ko change nahi kiya jata.

VPS par file copy/update karne ke baad pehle sirf dry-run:
```bash
python3 /opt/kidorbit-gateway/upgrade_multi_parent.py --dry-run
```
Dry-run successful ho to patch apply:
```bash
python3 /opt/kidorbit-gateway/upgrade_multi_parent.py
python3 -m py_compile /opt/kidorbit-gateway/gateway.py
```
Phir service restart aur health check sirf syntax check successful hone ke baad karein.

**Important:** Is early registration flow mein email verification, password reset/recovery, aur production-grade abuse protection abhi nahi hain. Isay public Play Store release ke liye ready na samjhein. Existing account `aliyasir571@gmail.com` ko preserve karna hai; us account ko delete ya recreate na karein. APK workflow manual-only hai aur final approval ke baghair build nahi karna.
