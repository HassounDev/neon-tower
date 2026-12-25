# NEON TOWER — Release checklist

Mandatory items before the public App Store release (Phase 6). Each line is
checked on a TestFlight build on a real iPhone unless stated otherwise, and
dated when done.

## 1. In-app purchases (from the Phase 3 acceptance, 2026-12-07)

Verified on 2026-12-07: one Sandbox purchase (Starter Bundle) end to end.
The App Store notification was received, the server verified it, it was
credited exactly once, and the correct Coins, Gems and Sunset skin were
granted.

**Still mandatory before release:**

| # | Test | Pass criteria | Done |
|---|---|---|---|
| IAP-1 | **Purchase cancellation**: start a purchase, cancel on the Apple sheet | Nothing credited; no ledger line; the Shop stays usable | ☐ |
| IAP-2 | **Refund**: refund a Sandbox purchase (Settings › App Store › Sandbox Account › Manage, or Apple's refund test flow) | `appStoreNotifications` receives REFUND; one `refund:<tx>` ledger line; balance reduced once; a second notification changes nothing | ☐ |
| IAP-3 | **Restoration after reinstall**: buy, delete the app, reinstall, sign in (Phase 4 account) | Purchased Coins / Gems / items are back, credited once (no duplicate) | ☐ |
| IAP-4 | **Every other pack**: Coins S/M/L, Gems S/M/L, Mega Bundle, Weekend Offer (when its promotion is visible) | Each grant matches `functions/src/catalog.json` exactly | ☐ |
| IAP-5 | Interrupted purchase: start a purchase, kill the app (or go offline) before the credit | Credited once on the next launch (reconciliation); transaction finished afterwards | ☐ |
| IAP-6 | Ask to Buy / pending (if a family account is available) | Nothing credited while pending; credited once when approved | ☐ |
| IAP-7 | Prices in another storefront (Sandbox tester in another region) | Localized price from StoreKit; no hardcoded price anywhere | ☐ |
| IAP-8 | Review screenshot | Replaced on all 9 products with a Shop screenshot showing **real prices** | ☐ |
| IAP-9 | Production | Production Firebase deployed (**explicit approval**), production notification URL set, prod Remote Config `purchases_enabled` turned on only at launch (**explicit approval**) | ☐ |
| IAP-10 | Submission | The 9 in-app purchases submitted together with the app version | ☐ |

## 2. Accounts and cloud data (Phase 4)

| # | Test | Done |
|---|---|---|
| ACC-1 | Sign in with Apple links the anonymous account; nothing lost | ☐ |
| ACC-2 | Reinstall → Sign in with Apple → wallet, purchases, progress restored | ☐ |
| ACC-3 | Second device with the same Apple ID → same wallet and progress | ☐ |
| ACC-4 | Account conflict (device data + existing Apple account) merges without loss or duplication | ☐ |
| ACC-5 | Offline play, then reconnect → everything synced, nothing duplicated | ☐ |
| ACC-6 | In-app account deletion works (App Store Guideline 5.1.1(v)) and revokes the Apple token | ☐ |
| ACC-7 | App Check enforced; requests without a valid attestation are refused | ☐ |
| ACC-8 | Guest account deletion: data gone, a new guest starts; deletion refused politely offline | ☐ |
| ACC-9 | Settings › Privacy policy opens https://hassoundev.github.io/privacy.html; Settings › Open-source licences lists the packages | ☐ |

## 3. Advertising (workstream Ads, docs/ADS_PLAN.md)

| # | Item | Done |
|---|---|---|
| ADS-1 | Ads.2 12-point TestFlight checklist accepted (owner) | ☐ |
| ADS-2 | `feature/ads` merged into `main` (**explicit approval**) | ✅ 2026-12-07 |
| ADS-3 | Production App ID / ad units, app-ads.txt on the approved domain (AD7), production switch (**explicit approval**) | ☐ |

## 4. Store and compliance (Phase 6)

App Privacy label (purchases, account, ads if active), age rating, privacy
policy and support URL (live 2026-12-07: https://hassoundev.github.io/privacy.html
and /support.html — set them in App Store Connect), screenshots and metadata, export compliance, final
regression pass.
