# Aristo Restaurant — Android app (Flutter)

Staff app for Aristo Restaurant: tables, orders, kitchen tickets (KOT), GST bills and the day's sales.
It talks to the web API at `https://aristo.org.in/resturant/api/v1` ([resturant](https://github.com/akashramolia/resturant) repo).

## Screens (by role)

| Tab | Who | What |
|---|---|---|
| Tables | owner, manager, cashier, waiter | Free / occupied table grid; tap to start or open an order |
| Orders | same | Open and billed orders; new takeaway or delivery order |
| Order | same | Menu picker (categories, search, veg / non-veg dot, notes), send KOT, cancel item, bill |
| Bill | owner, manager, cashier | Discount (% or ₹), service charge, live CGST / SGST preview, cash / UPI / card or split, print / share the bill |
| Kitchen | owner, manager, kitchen | Open KOTs, refresh every 15 s, start / ready / served |
| Reports | owner, manager, cashier | Sales, bills, average bill, GST, payment modes, top items for any day |
| More | everyone | Today's bills, menu stock on / off, sign out |

Menu, tables, staff and settings are managed on the web panel (`/resturant/app`).

## Getting the APK

Flutter does not need to be installed on your laptop. GitHub Actions builds the app:

- Every merge to `main` builds the APK and updates the **latest** release:
  https://github.com/akashramolia/Restaurant-app/releases/latest → `aristo-restaurant.apk`.
- Each run also keeps the APK, the 32-bit APK and the Play Store bundle (`.aab`) as run artifacts.
- A `v*` tag (e.g. `v1.0.0`) publishes a versioned release.

Release signing: add the repo secrets `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`
and `ANDROID_KEY_PASSWORD` (same names as the Aristo Billing app). Without them the APK is signed with a debug key:
fine to install and test, not accepted by the Play Store.

## Develop

```bash
flutter pub get
flutter run --dart-define=API_BASE=http://10.0.2.2:8000/resturant/api/v1   # local server from the emulator
dart format lib test && flutter analyze && flutter test
```
