# CLAUDE.md — Aristo Restaurant app (Flutter)

Android staff app for the Aristo Restaurant API (`akashramolia/resturant`, `/resturant/api/v1`).

- Flutter 3.50 with `material_ui` (Material is a separate package in this Flutter). Keep dependencies minimal: `http`, `shared_preferences`, `intl`, `url_launcher`.
- Money arrives as strings with 2 decimals; never do float maths on it. The server computes every bill total (`preview-bill`, `bill`).
- Roles decide the tabs (`AppUser.canTakeOrders`, `canBill`, `canUseKitchen`, `canManage`); the server enforces the same roles.
- Flutter is not installed on Akash's laptop: APK/AAB come from `.github/workflows/build-apk.yml`. Never commit signing keys.
- Before a PR: `dart format lib test && flutter analyze && flutter test`.
