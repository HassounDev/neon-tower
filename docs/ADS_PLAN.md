# NEON TOWER — Ads & Mediation Plan (workstream "Ads")

Approved strategy (2026-12-06): Google AdMob **with mediation**, iOS only,
Flutter 3.38.10. This decision supersedes the earlier "no AdMob before
Phase 4" rule. The work runs as a **separate workstream**, parallel to
Phase 3.8 (Apple IAP), which stays unchanged.

Formats in the MVP: **Rewarded** (Second Chance) and **Interstitial** (after
results). **No banners.**

Hard rules for this workstream:

- The economy (`EconomyConfig`, prices, rewards, wallet) and the purchase
  implementation are not modified.
- No production ads during development or automated tests.
- No paid service, and no third-party commercial agreement (AdMob terms,
  AppLovin, Unity, Meta), without explicit approval.

Status (2026-12-07): **Ads.2 merged into `main`** with the owner's approval (Google test IDs only; production hard switch off). The 12-point TestFlight checklist (§7) is still to be run, on the merged build.

---

## 0. Inspection results (2026-12-06)

| Item | Finding |
|---|---|
| Flutter / Dart | 3.38.10 / 3.10.9. Every package below declares `flutter >=3.38.1`, `sdk >=3.10.0`, so **no toolchain change**. |
| `google_mobile_ads` | **9.2.0** (2026-10-21), iOS `Google-Mobile-Ads-SDK ~> 13.13`, iOS ≥ 13.0. It is the same version Muslim Prayer runs in production builds next to Firebase iOS 12.19.0, so the combination is proven. |
| `gma_mediation_applovin` | 2.7.0 (needs `google_mobile_ads ^9.1.0`), pod `GoogleMobileAdsMediationAppLovin ~> 13.7`, iOS ≥ 13, Swift 6 |
| `gma_mediation_unity` | 1.12.1 (`^9.1.0`), pod `GoogleMobileAdsMediationUnity ~> 4.22`, iOS ≥ 13 |
| `gma_mediation_meta` | 1.7.2 (`^9.1.0`), pod `GoogleMobileAdsMediationFacebook ~> 6.22`, iOS ≥ **15** (our target is 15.0, so OK) |
| iOS target | 15.0 (Podfile + project), above every requirement. CI uses Xcode 27 on Codemagic, which meets the SDK's Xcode 16+ requirement. |
| Local Mac | No Xcode, so iOS builds stay on Codemagic and GitHub Actions, as today. |
| Architecture guard | `test/architecture/import_rules_test.dart` already forbids `google_mobile_ads` outside `lib/infrastructure/`. |
| Second Chance | `SecondChancePanel` (gameplay/presentation) pays Coins or Gems through `WalletService`. `StackSimulation.canRevive` already allows **one revive per run**. A revived run is capped at 1 star (Levels) and never sets a best score (Infinity). |
| Results | Level and Infinity screens show a `ResultPanel` after `_onFinished`. Leaving that panel (Retry / Next / Back) is the natural break for an interstitial. |
| Muslim Prayer | Has a full AdMob + UMP implementation (`lib/features/ads`, docs/ADMOB_AND_ADVERTISING.md): policy engine, managers, consent service, load timeout, test-ID enforcement. It has **no mediation**. Its design is reused (patterns only, no code or credentials copied). |
| AdMob account (update) | Activated by the owner on 2026-12-06 (Google account `ucf.hassoun@…`). AdMob › Payments shows the payments account **"AdSense (Morocco)"** (publisher `pub-9541787435036345`, individual, EUR). The owner's tax residence is France: a payments profile's country cannot be edited in place, so this must be resolved (keep, or close and recreate in France) **before** any app, ad unit or earnings (AD6). Nothing was changed. |
| AdMob account (initial) | The Google account signed in in the browser has **no AdMob account**. AdMob offers to create one linked to the existing **AdSense publisher account** (Morocco, EUR payments, individual). Creating it means accepting the AdMob terms, so it is **your** step (AD6). Muslim Prayer's doc also records its AdMob access as unavailable. |

---

## 1. Mediation architecture

```
lib/infrastructure/ads/                  ← only place importing google_mobile_ads
  ads_gateway.dart          AdsGateway interface: initialize(), loadRewarded(),
                            loadInterstitial(), show…(), openAdInspector(),
                            adapterStatuses(); RewardedHandle / InterstitialHandle
  google_ads_gateway.dart   google_mobile_ads implementation (+ request config:
                            content rating, test devices, load timeout)
  consent_service.dart      ConsentService interface + UMP implementation
                            (consent info update, form, canRequestAds,
                            privacy options, debug geography)
  noop_ads_gateway.dart     tests, unsupported builds, kill switch

lib/features/ads/
  domain/  ads_config.dart        Remote Config `ads_config` model + validation
           ad_policy.dart         every show / load decision, with a reason
           interstitial_pacing.dart  completed-run counter, time gap, grace
           ad_unit_ids.dart       Google test IDs (dev) vs config IDs (prod)
  data/    ads_state_repository.dart  run counter, last impression (prefs)
  presentation/
           ads_providers.dart     config, consent, policy, managers
           rewarded_ad_manager.dart     preload, show, reward-once
           interstitial_ad_manager.dart preload, show at result exit
           rewarded_second_chance_button.dart
           ads_diagnostics_screen.dart  dev builds only
```

**Mediation is configured server-side in AdMob**, through mediation groups
for each format with bidding and waterfall sources. The app only links
adapters: one pub package and pod per network, plus a line in the
diagnostics. The policy, managers and UI never know which network served the
ad. Adding or removing a network is a dependency change plus an AdMob console
change.

**Decision flow** (each refusal carries an `AdBlockReason`):

1. Environment: test IDs in development, real IDs only in production.
2. Remote master switch.
3. Format and placement switches.
4. UMP `canRequestAds()`.
5. Ad ready (loaded and not expired).
6. Runtime state: gameplay active, another full-screen ad, Second Chance
   panel open.
7. Pacing (interstitial only).

Screens never call the SDK.

**Fallback and robustness**

- Waterfall and bidding fallback between networks is handled by AdMob
  mediation itself.
- In the app:
  - Each load is abandoned after 30 s (a late ad is disposed).
  - Retry with backoff (30 s → 1 min → 2 min → … ≤ 10 min).
  - Ads expire after 1 h and are reloaded.
  - One preload per format.
  - If an ad is not ready, the option is simply unavailable. The game never
    waits for an ad, and no flow depends on one.
- Kill switches: Remote Config `ads_config.enabled` and per-placement flags.
  A hard compile-time `productionAdsApproved = false` stays until launch
  approval (Muslim Prayer model).

**Diagnostics** (development builds, Settings › Developer › Ads):

- Consent status and `canRequestAds`; ATT status.
- SDK initialization with **every adapter's state, latency and
  description** (`InitializationStatus.adapterStatuses`).
- Last load or show result per placement, with error codes; pacing counters.
- Buttons: open **Ad Inspector** (Google's mediation debugging tool: test each
  ad source, see the waterfall), reset consent, force-load.

---

## 2. Network selection (recommendation)

| Network | Role | Rationale |
|---|---|---|
| **Google AdMob** | **Launch**, always on | Base demand, mediation hub, UMP consent, Ad Inspector. No extra account beyond AdMob. |
| **AppLovin** | **Launch** (first partner, bidding) | Strongest demand for casual and arcade games on iOS rewarded and interstitial. Supports AdMob **bidding** (no manual eCPM floors to maintain). Free account. |
| Unity Ads | Phase +1 (2–4 weeks after launch) | Strong game demand and bidding support. Added once there are real fill and eCPM data to show it helps; each extra SDK adds binary size, privacy review and consent surface. |
| Meta Audience Network | Later, optional | On iOS it fills mostly with ATT opt-in. It needs a Meta Business account and app review, and has the highest setup cost. |

**Smallest reliable launch setup: AdMob + AppLovin (bidding), for rewarded
and interstitial.** Development starts with AdMob alone (steps Ads.2–Ads.4).
AppLovin comes only when the AdMob path is verified on TestFlight.

---

## 3. Accounts and configuration needed

| # | What | Who | Cost / commitment |
|---|---|---|---|
| 1 | **AdMob account**: activate on the Google account, linked to the existing AdSense publisher profile, and accept the AdMob terms | **You** | Free; commercial terms with Google, so needs your approval (AD6) |
| 2 | AdMob **app** "Neon Tower Stack" (iOS), added manually; linked to the App Store listing after release | Me in the browser, you confirm | Free |
| 3 | Ad units: `second_chance_rewarded` (Rewarded), `run_end_interstitial` (Interstitial) | Me, you confirm | Free |
| 4 | AdMob **Privacy & messaging**: GDPR message (EEA, UK, Switzerland) with the ad partners list (Google + AppLovin, later Unity); US state regulations message; IDFA explainer message (if AD2) | Me, you confirm and publish | Free |
| 5 | Blocking controls: content rating G (AD5); block sensitive categories (gambling, dating, alcohol, politics…) | Me, you confirm | Free |
| 6 | **app-ads.txt** on the developer website (must be the marketing or support URL of the App Store listing). Required for full demand. | You (needs a domain, see AD7) | Hosting only |
| 7 | **AppLovin** account (dash.applovin.com): SDK key, report key; AdMob mediation group with AppLovin bidding | You create it, then I configure | Free; AppLovin terms, needs approval |
| 8 | Unity Ads / Meta accounts | Later | Free; terms, needs approval |
| 9 | Test devices: your iPhone's IDFA registered as an AdMob test device (and AppLovin test mode) | Me, you read the ID from the diagnostics | — |

Payments: AdMob payouts use the AdSense payment profile (bank and tax
details). No payment is ever made by us; ads only earn.

---

## 4. Flutter dependencies and iOS requirements

| Step | Dependencies |
|---|---|
| Ads.2 | `google_mobile_ads: 9.2.0` (exact pin), which brings in UMP (`GoogleUserMessagingPlatform`) |
| Ads.5 | `gma_mediation_applovin: 2.7.0` (exact pin) |
| Later | `gma_mediation_unity`, `gma_mediation_meta` |

No ATT package: the ATT prompt is triggered by UMP's IDFA explainer message
(AD2), so no extra dependency is needed.

`ios/Runner/Info.plist`:

- `GADApplicationIdentifier` = `$(GAD_APPLICATION_IDENTIFIER)`. The value
  comes from `ios/Flutter/*.xcconfig`, overridden in Codemagic:
  - `ios-testflight` (dev) uses **Google's sample App ID**
    `ca-app-pub-3940256099942544~1458002511`;
  - `ios-release` (prod) uses the real App ID from a Codemagic variable,
    once approved.
- `GADDelayAppMeasurementInit` = true.
- No `NSUserTrackingUsageDescription` (AD2: ATT only if the final setup
  requires tracking; checked by the platform test).
- `SKAdNetworkItems`: Google's list, plus AppLovin's list at Ads.5. A test
  checks that the list is present and has no duplicates.

Podfile: no change expected (iOS 15 platform, CDN source, Firebase 12.19.0
pin). If needed, `GoogleUserMessagingPlatform` stays at the version the plugin
resolves.

A platform test (`test/platform/ios_project_test.dart`) will check:

- the App ID key and the plist keys above;
- that a dev configuration never carries a non-sample App ID;
- that release carries an App ID, because the SDK crashes at launch without
  one.

Privacy manifests ship inside the Google and AppLovin SDKs; the App Store
privacy label is updated in Phase 6.

---

## 5. Consent and privacy

**Startup**, after the first frame and never blocking gameplay:

1. `ConsentInformation.requestConsentInfoUpdate`.
2. `loadAndShowConsentFormIfRequired`. In the EEA, UK and Switzerland this
   shows the GDPR form with all active partners. In US regulated states it
   applies the US message.
3. iOS ATT (**AD2, conditional**): not requested in Ads.2. It is added only
   if the final configuration (AppLovin and the other partners) actually
   needs tracking covered by ATT; then through UMP's IDFA explainer, after
   and separate from the GDPR choice. Without ATT, ads are served without the
   IDFA.
4. If `canRequestAds()` → `MobileAds.initialize()`, then preload rewarded
   and interstitial. Otherwise, no ad request at all.

The **mediation partners receive the consent** through Google's consent
signals (TCF string and Additional Consent), which the official adapters
read. AppLovin and Unity are added to the GDPR message's ad partners list
when they are activated. The diagnostics show the TCF and AC strings.

Further rules:

- **Errors** (offline, misconfiguration): consent is never assumed. The
  choice UMP saved in an earlier session still applies; no choice means no
  ads.
- **Privacy options**: Settings › Privacy › "Ad privacy choices" opens UMP's
  privacy options form when UMP requires it. A new choice discards loaded ads
  and reloads them only if allowed.
- **Development**: EEA debug geography (`--dart-define=UMP_FORCE_EEA`), test
  device ids, and a "Reset consent" tool.
- **No data to the ad SDKs**: no user id, uid, keywords or custom targeting.
  Content rating G (AD5). Not child-directed (general audience). This is to
  be confirmed with the age rating in Phase 6.
- **Firebase**: no Analytics is linked to ads. FIREBASE_ARCHITECTURE §7
  privacy note updated.

---

## 6. Reward validation and duplicate prevention

**Rewarded Second Chance**:

1. After a miss, the panel offers Coins, Gems, **Watch ad** and Decline. The
   ad option is disabled with "Ad unavailable" when no ad is ready; the other
   options are unchanged.
2. Tapping **Watch ad** takes a **single-use ticket bound to the current run**
   (run id) and shows the ad.
3. The revive happens **only if `onUserEarnedReward` fired** for that ad, and
   only when the ad is dismissed (the game resumes on screen). An early
   close, load failure, show failure or a timeout means **no revive**, and
   the panel stays with its options.
4. Duplicate protection on three levels:
   - the ticket is consumed once, so duplicate reward callbacks are ignored;
   - the panel cannot start a second ad while one is in flight;
   - `StackSimulation.canRevive` allows one revive per run, whatever the
     payment method (existing rule, tested).
5. The fairness rules are unchanged: a revived run is capped at 1 star and
   never sets a best score.

**Server-side verification (SSV): evaluated.**

- AdMob supports SSV callbacks (a signed URL to a Cloud Function, verified
  with Google's published ECDSA keys, idempotent on `transaction_id`). It
  works for AdMob and for mediated sources that report rewards to AdMob; this
  is to be confirmed for each partner with the Ad Inspector.
- **Recommendation (AD3):** SSV does **not** gate Second Chance. The reward
  is an in-run, offline-capable, non-persistent revive with no value outside
  the run. Waiting for a server round-trip would stall the game and fail
  offline, and the client callback plus the per-run ticket is the standard
  for this kind of reward.
- **Rule for the future:** any rewarded ad that grants **persistent value**
  (Coins, Gems, items) must use SSV and be credited by a Cloud Function, the
  same principle as purchases. No such placement is planned.

**Interstitial pacing** (AD4):

- Counted on **completed runs** (a result was shown, in Levels or Infinity).
  A revived run counts once.
- Shown when the player **leaves the results panel** (Retry / Next / Back),
  every **3** completed runs. It is never shown during play, over the Second
  Chance panel, or right after a rewarded ad in the same run.
- Further conditions:
  - at least **60 s** between full-screen ads;
  - none before the **3rd completed run after install**;
  - none if the app returned from the background less than 5 s ago.
- If the ad isn't ready, nothing happens and the counter waits for the next
  natural break.

**Remote Config `ads_config`** (validated; Remote Config can only restrict,
never bypass consent, test-mode or hard bounds):

```json
{
  "schema_version": 1,
  "enabled": true,
  "rewarded_second_chance": true,
  "interstitial": {
    "enabled": true,
    "every_completed_runs": 3,
    "min_interval_seconds": 60,
    "first_after_completed_runs": 3
  },
  "ad_units_ios": { "rewarded": "", "interstitial": "" }
}
```

- Bounds (AD4 values are the minimums: Remote Config can only make
  interstitials rarer): `every_completed_runs` 3–20,
  `min_interval_seconds` 60–3600, `first_after_completed_runs` 3–50.
- Development builds **always** use Google's demo unit ids and ignore
  `ad_units_ios`. Production rejects demo-publisher ids.
- Default when absent or invalid: everything **off**.

---

## 7. TestFlight testing plan

**Ads.2 acceptance checklist (12 points).** Build from `feature/ads`, dev
Firebase, Google test App ID and test units (every ad shows a "Test Ad"
label). The tester is in France, so the real UMP geography is the EEA.

| # | Test | Pass criteria |
|---|---|---|
| 1 | Fresh install (delete the app first), launch | Google's consent form appears after the home screen; the game is usable meanwhile |
| 2 | Reinstall, choose "Do not consent" / manage options → reject all | Settings › Ads diagnostics: *Can request ads* false, no loads; Second Chance shows only Coins / Gems / No thanks |
| 3 | No ATT | Apple's "Allow tracking" prompt never appears (AD2) |
| 4 | Consent, then miss in a level → *Watch an ad to continue* → watch to the end | Game continues once; the level can complete with 1 star max; Coins / Gems unchanged |
| 5 | Miss → watch → close the ad early (if the test ad allows) | No revive; "The ad was not finished" note; the panel options remain |
| 6 | Airplane mode, relaunch, miss | *Ad unavailable* (disabled); Coins / Gems / No thanks work |
| 7 | Revive with the ad, then miss again | No Second Chance panel (one per run) |
| 8 | Play 9 short runs (Levels or Infinity), leaving each result with Retry / Next / Home | Interstitial when leaving results after runs 3, 6, 9 (≥ 60 s apart); never during play or over Second Chance |
| 9 | Remote Config (dev) `ads_config.interstitial.every_completed_runs: 5`, relaunch | New frequency (diagnostics shows 5) |
| 10 | Remote Config (dev) `ads_config.enabled: false`, relaunch | No consent form, no ad requests, no ad option |
| 11 | Settings › Ads diagnostics | Consent state, SDK version, adapter list (Google ready), placements, pacing; *Open Ad Inspector* opens it or shows Google's reason (it may require a registered test device) |
| 12 | Settings › Ad privacy choices | Google's privacy options form opens; withdrawing consent removes the ad option at once |

Tests 9–10 change `ads_config` on the **dev** Remote Config only (asked before
doing it) and are reverted afterwards.

Original plan by build:

All dev TestFlight builds use Google's **sample App ID and demo units**
(labelled "Test Ad"), so no real ad is ever served during development.

| Build | Test | Pass criteria |
|---|---|---|
| Ads.2 (AdMob only, demo) | 1. Fresh install in the EEA debug geography | GDPR test form appears; after "Consent", ads load |
| | 2. "Do not consent" | No ad request (diagnostics); Second Chance still offers Coins and Gems |
| | 3. ATT (if AD2) | Explainer, then Apple prompt, once; "Ask App not to Track" → ads still work, non-personalized |
| | 4. Miss → Watch ad → watch to the end | Revive once; the run continues; 1 star max / no best score |
| | 5. Watch ad → close early | No revive; panel options still there |
| | 6. Airplane mode → miss | "Ad unavailable"; Coins and Gems options work |
| | 7. Revive, then miss again | No second Second Chance offer |
| | 8. Interstitial over 9 completed runs | Shown on leaving results after runs 3, 6, 9 (≥ 60 s apart); never during play |
| | 9. Remote Config `every_completed_runs: 5` | New frequency applies after the next fetch |
| | 10. Remote Config `enabled: false` | No ad request at all |
| | 11. Diagnostics | Adapter list (Google ready), consent state, Ad Inspector opens |
| | 12. Settings › Ad privacy choices | Form opens; withdrawing consent stops ads at once |
| Ads.4 (real account, still test) | Real App ID on your iPhone **registered as a test device** only | Test ads from the real units; UMP shows the real published message |
| Ads.5 (AppLovin) | Diagnostics and Ad Inspector | AppLovin adapter "ready"; single-source test ads for rewarded and interstitial; consent forwarded |

Automated tests use a `FakeAdsGateway` and a fake consent service, so the
SDK is never touched in tests. They cover:

- the policy matrix and config validation and bounds;
- reward-once, early close, failures and timeouts;
- pacing, consent states and revocation;
- that the Second Chance panel with ads unavailable is unchanged;
- architecture rules and the platform plist checks.

---

## 8. Steps (workstream "Ads")

| Step | Scope | Needs you |
|---|---|---|
| **Ads.1** | This plan + roadmap/doc updates | Approve AD1–AD7 |
| **Ads.2** ✅ implemented | AdMob core with **Google test IDs** (no account needed): gateway, UMP (no ATT, AD2), policy, `ads_config`, rewarded Second Chance, interstitial pacing, diagnostics + Ad Inspector, fakes and tests, plist and platform tests. TestFlight build. | TestFlight acceptance (§7 checklist) |
| **Ads.3** | AdMob account activation; app, ad units, Privacy & messaging, blocking controls | AdMob terms (AD6); confirm each form |
| **Ads.4** | Production plumbing: real App ID in `ios-release` only, `ads_config` on prod Remote Config (off), SKAdNetwork list, app-ads.txt, test-device verification. `productionAdsApproved` stays false. | Domain for app-ads.txt (AD7) |
| **Ads.5** | AppLovin bidding: account, adapter, mediation groups, Ad Inspector test on TestFlight | AppLovin terms (approval) |
| Later | Unity Ads, then Meta (optional); production activation at launch (Phase 6) | Approvals |

Branching: the work is done on a **`feature/ads`** branch so `main` stays
ready for Phase 3.8. It is merged into `main` after Ads.2 passes CI and
TestFlight. Codemagic can build the branch on demand.

---

## 9. Risks

| Risk | Mitigation |
|---|---|
| Interstitials hurt retention in a short-session arcade game | 1 per 3 runs, 60 s gap, grace on first runs, remote tuning, never during play |
| SDK size and startup time grow with each adapter | One partner at launch; initialization after the first frame and after consent |
| Policy issues (placement, "click to continue") | Interstitial only at a natural break; the rewarded option is explicit, opt-in and clearly labelled; Ad Inspector and policy center check before launch |
| No app-ads.txt → reduced demand | Domain needed before production (AD7) |
| Account creation with the AdSense profile may require address or PIN verification | Done by you; it is not blocking for Ads.2 (demo IDs) |
| Mediated network fills poorly without ATT | AD2: UMP explainer + ATT; AdMob alone still fills non-personalized |

---

## AdMob production IDs (Ads.3, created 2026-12-07)

Created in the owner's AdMob account (Google account `ucf.hassoun@…`,
payments profile "AdSense (Morocco)"). These IDs are not secrets (they ship
inside the app) but are used **only by production builds**, and only once
`productionAdsApproved` is turned on with the owner's approval. Development
and TestFlight builds keep Google's test IDs.

| Item | ID |
|---|---|
| App "Neon Tower Stack" (iOS, not yet listed) | `ca-app-pub-3448114488470976~7172348662` |
| Rewarded, `second_chance_rewarded` (reward: 1 × SecondChance) | `ca-app-pub-3448114488470976/5181765095` |
| Interstitial, `run_end_interstitial` | `ca-app-pub-3448114488470976/5425307673` |

Status: "Requires review, limited ad serving" until the app is published and
its App Store listing is linked in AdMob (normal for an unpublished app).

Blocking controls (2026-12-07, owner's decision):
- **Maximum ad content rating: PG** (account setting, saved and verified;
  T and MA blocked). AdMob estimated vs MA: G −36 to −69 % revenue, PG −31 to
  −64 %; the owner chose PG. The app requests PG too
  (`google_ads_gateway.dart`).
- **Sensitive categories blocked (8 of 11):** Dating, Get Rich Quick,
  Politics, References to Sex, Religion, Sensationalism, Sexual &
  Reproductive Health, Social Casino Games. Still allowed: Cosmetic
  Procedures & Body Modification, Drugs & Supplements, Weight Loss (owner's
  decision 2026-12-07: keep allowed). Alcohol and real-money gambling are AdMob restricted categories,
  blocked unless opted in.

**AD7 done (2026-12-07):** developer website on GitHub Pages,
https://hassoundev.github.io (home, privacy policy, support page,
`app-ads.txt` with `google.com, pub-3448114488470976, DIRECT,
f08c47fec0942fa0`). It must be the App Store listing's Marketing / Support
URL so AdMob can verify app-ads.txt once the app is published.

**Consent messages (2026-12-07), saved as drafts, owner to publish:**
- "Neon Tower Stack GDPR" (European regulations: EEA, UK, Switzerland): app
  Neon Tower Stack only; English + French; buttons Consent, **Do not
  consent** (enabled for all regions, CNIL guidance) and Manage options;
  Google's standard purposes; privacy policy URL
  https://hassoundev.github.io/privacy.html set on the app.
- "Neon Tower Stack US states": app Neon Tower Stack only; English; Google's
  standard opt-out form.
- These messages are served only to the production App ID; development and
  TestFlight builds use Google's sample App ID (Google's test messages).
- Side effect to clean up: while setting the app's privacy policy URL, the
  same URL was also saved by mistake on the unrelated old Android app
  "Moto G HD Wallpaper" in this AdMob account (the field cannot be emptied
  in that dialog). Owner to decide: leave it (harmless if that app is
  inactive) or replace it with that app's own policy URL.

Still to do in Ads.3: publish the two messages (owner), test device. Ads.4: production App ID in the release build, units in the
production Remote Config `ads_config`, SKAdNetwork list, app-ads.txt on the
developer website (AD7).

## 10. Decisions

**Update 2026-12-07 (owner): launch with AdMob only.** AppLovin refused the
publisher sign-up ("not accepting new publisher accounts"). AD1 becomes:
AdMob alone at launch; a second network (Unity Ads, or AppLovin reapplied
once the app is live) is added after launch through its official AdMob
adapter. AD2: no App Tracking Transparency prompt at launch (no mediation
partner needing the IDFA); to revisit with the second network. Production
ads remain behind `productionAdsApproved` and the owner's approval.

### Original decisions

Approved 2026-12-06: **AD1** (AdMob + AppLovin; start with AdMob only;
AppLovin after partner setup and testing; Unity evaluated 2–4 weeks after
launch; Meta optional), **AD3** (no SSV for Second Chance; SSV mandatory for
any persistent reward), **AD4** (rules above), **AD5** (G, revised to PG
on 2026-12-07). **AD2**
conditional: UMP first, ATT only if the final configuration requires
tracking, GDPR consent and ATT kept separate. **AD6** decided 2026-12-07:
use the existing AdMob account with the **"AdSense (Morocco)"** payments
profile, as is (owner's decision; no profile created or changed). **AD7** approved in principle.
Proposal (2026-12-07): a GitHub Pages **user site** at the domain root
(`<account>.github.io`, a registrable domain because `github.io` is on the
Public Suffix List), also hosting the privacy policy and support pages;
waiting for the owner's confirmation before anything is published.

Original proposal:

| # | Decision | Recommendation |
|---|---|---|
| **AD1** | Launch mediation set | AdMob + **AppLovin** (bidding); Unity 2–4 weeks after launch; Meta later, optional |
| **AD2** | App Tracking Transparency | **Yes**, through UMP's IDFA explainer message, after the GDPR choice. Adds `NSUserTrackingUsageDescription`; the privacy label then declares tracking (Phase 6). |
| **AD3** | SSV for Second Chance | **Not gating** (client reward callback + per-run ticket); SSV is mandatory for any future persistent reward |
| **AD4** | Interstitial rules | On leaving results, every 3 completed runs, ≥ 60 s apart, none before the 3rd completed run, all remotely tunable within bounds |
| **AD5** | Max ad content rating | **G** → revised to **PG** on 2026-12-07 (owner) |
| **AD6** | AdMob account | Activate on the current Google account, linked to the existing AdSense publisher profile (you accept the terms) |
| **AD7** | Developer website for app-ads.txt (and App Store marketing URL) | Your domain; needed before production, not for Ads.2 |

---

## 11. Ads.2 implementation (2026-12-06, branch `feature/ads`)

| Layer | Files |
|---|---|
| Infrastructure (only `google_mobile_ads` importers) | `lib/infrastructure/ads/ads_gateway.dart` (interface, `NoAdsGateway`), `google_ads_gateway.dart` (SDK, content rating G, adapter statuses, Ad Inspector), `consent_service.dart`, `google_consent_service.dart` (UMP) |
| Domain (pure Dart) | `lib/features/ads/domain/ads_config.dart` (schema, bounds, defaults), `ad_policy.dart` (`productionAdsApproved = false`, test IDs, unit selection, block reasons), `interstitial_pacing.dart` |
| Data | `lib/features/ads/data/ads_state_repository.dart` (pacing survives restarts) |
| Presentation | `ads_providers.dart` (`adsConfigProvider`, `AdsController`: consent → SDK → preload, 30 s load timeout, backoff 30 s → 10 min, 1 h expiry, late answers disposed, reward once per run, pacing), `rewarded_second_chance_button.dart`, `ads_diagnostics_screen.dart` (development only, `/settings/ads`) |
| Wiring | `SecondChancePanel.extraAction` (gameplay stays ads-free); Level and Infinity screens: `recordCompletedRun` on results, `maybeShowInterstitial` before Retry / Next / Home; Settings: *Ad privacy choices* (when UMP requires it) and diagnostics (development); `main.dart`: ads start after the online start-up, resume listener |
| iOS | `Info.plist`: `GADApplicationIdentifier = $(GAD_APPLICATION_IDENTIFIER)`, `GADDelayAppMeasurementInit`; `ios/Flutter/{Debug,Release}.xcconfig`: Google's sample App ID |
| Tests | `test/features/ads/` (domain, controller, widgets) with `FakeAdsGateway` / `FakeConsentService`; architecture rule (SDK only in `infrastructure/ads`); platform test (plist, sample App ID, no ATT, exact pin, no adapters) |

Not changed: economy (`EconomyConfig`, prices, wallet), purchases, Second
Chance prices and fairness rules, Apple IAP workstream.

Known limits:

- The Ad Inspector may refuse to open unless the iPhone is a registered test
  device. Its id is only visible in Xcode logs, or after AdMob test-device
  registration (Ads.3).
- UMP debug geography (`UMP_FORCE_EEA`) also needs a test device id; in
  France the real geography already shows the GDPR form.
