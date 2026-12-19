# Echo Courier — Google Play Publishing & Security Checklist

## 1. Security & Anti-Tamper Already Built In
- **Signed Save Integrity (`core/save_manager.gd`)**:
  - Saves to `user://echo_courier_save.dat` with a salted SHA-256 signature (`HashingContext.HASH_SHA256`), atomic temp-file writes, and automatic `.bak` backup recovery.
  - Clamps all values (`coins`, `upgrades`, `best_score`, `streak`) on load and rejects tampered payloads.
  - Guards Daily Contracts & Login Streak against backwards system-clock manipulation.
- **Monetization & AdMob Compliance (`core/ad_manager.gd`)**:
  - Uses Google Official **Test Ad Unit IDs** by default (`mock_mode = true` on desktop).
  - Single-flight lock (`_ad_in_progress`) prevents double-tap reward exploits.
  - Interstitials are strictly blocked during active gameplay (`is_run_active`), capped to once every 3 runs with a 60s cooldown, and completely bypassed when `no_forced_ads` is owned.
  - Rewarded payouts (Revive, 2x Coins, Mystery Drop) are granted **only** in the `rewarded_completed` callback.
  - Includes GDPR / UMP personalized-ads toggle inside `Settings & Privacy`.
- **Google Play Billing (`core/iap_manager.gd`)**:
  - Idempotent non-consumable handling (`remove_forced_ads`, `starter_pack`) and `restore_purchases()` support.

## 2. Before Exporting the Release `.aab` in Godot 4
1. **Unique Package Name & Keystore**:
   - In `Project -> Export -> Android`, set a unique `package/unique_name` (e.g., `com.yourstudio.echocourier`).
   - Generate a private upload keystore (`keytool -genkey -v -keystore release.keystore ...`) and configure it in Android Export Settings (**never commit `.keystore` or passwords to git**).
   - Export as **Android App Bundle (`.aab`)** with `arm64-v8a` (and optionally `armeabi-v7a`) enabled, targeting Google Play's required API level (`targetSdkVersion >= 34/35`).
2. **Replace Test Ad Unit IDs (Only for Release)**:
   - Install the Godot AdMob plugin (`PoingGodotAdMob`) + Google Play Billing plugin (`GodotGooglePlayBilling`) in `addons/`.
   - Replace `android_interstitial_id` and `android_rewarded_id` in `core/ad_manager.gd` with your real AdMob IDs and connect your native UMP consent form in `ensure_consent_resolved()`.
   - Configure the 3 matching product IDs in Google Play Console: `remove_forced_ads`, `starter_pack`, `coin_pack_small`.
3. **Google Play Console Declarations**:
   - **Data Safety**: Declare device/ad identifiers if AdMob is enabled; note that game saves remain local on-device (`user://`).
   - **Privacy Policy URL**: Host a simple privacy policy URL explaining AdMob & UMP consent (required by Play Console when ads or billing are present).
   - **Internal Testing Track**: Test real test-card IAPs and test ads on a physical Android phone via Google Play Internal Testing before rolling out to Production.
