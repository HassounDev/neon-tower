# NEON TOWER — Apple In-App Purchase Architecture [Proposed]

No product is configured and no purchase has been attempted.

## 1. Packages

- `in_app_purchase` 3.3.1 + `in_app_purchase_storekit` 0.4.13 (newest usable on
  Flutter 3.38). StoreKit 2 is the plugin default since 0.4.0 (changelog).
- Later 0.4.14–0.4.17 releases (not usable on our pin) contain StoreKit 2 fixes;
  the exact fixes we would miss must be reviewed in Phase 3 and tested on
  TestFlight. [Not tested]
- Wrapped by `StoreKitGateway` (interface) in `lib/infrastructure/store/`; the
  rest of the app never imports the plugin.

## 2. Product model

All products are **consumables** (currency). No subscriptions, no randomized
paid items (no loot boxes).

| Product ID (proposal) | Type | Grant (server-defined) |
|---|---|---|
| `com.allcomp.neontower.coins.s` / `.m` / `.l` | Consumable | e.g. 5k / 15k / 40k coins |
| `com.allcomp.neontower.gems.s` / `.m` / `.l` | Consumable | e.g. 50 / 150 / 400 gems |
| `com.allcomp.neontower.bundle.starter` | Consumable | coins + gems (+ cosmetic) |
| `com.allcomp.neontower.bundle.mega` | Consumable | coins + gems |
| `com.allcomp.neontower.promo.<campaign>` | Consumable | promotional bundle, shown only inside a Remote Config time window |

Domain types: `IapProduct { id, kind (coins|gems|bundle|promo), displayGrant }`,
`Grant { coins, gems, items[] }`. **Prices come from StoreKit** (localized),
**grants come from the server catalog**; the client's copy is display-only.

Promotions: StoreKit "promotional offers" apply to auto-renewable
subscriptions only, so consumable promotions are implemented as **separate
promo product IDs** enabled by Remote Config. Whether App Store offer codes are
available for consumables on your account must be checked in App Store Connect
before planning around them. [Manual]

## 3. Transaction lifecycle

```
App start ─► subscribe purchaseStream (in main(), before UI)  ◄─ StoreKit redelivers unfinished transactions
User taps pack ─► PurchaseCoordinator.buy(productId)
   ─► StoreKitGateway.buyConsumable(product, autoConsume: true, applicationUserName/appAccountToken = user UUID)
purchaseStream event:
   pending   ─► UI "waiting for approval" (Ask to Buy); nothing credited
   canceled  ─► clear UI; completePurchase if pendingCompletePurchase
   error     ─► show error; completePurchase if required
   purchased ─► verify ─► credited? ─► completePurchase ─► refresh wallet
   restored  ─► (not expected for consumables) treat like purchased → verify (idempotent)
```

Rules:

1. **Never call `completePurchase` before the server has credited** (or
   returned "already credited"). If the app dies or is offline, StoreKit keeps
   the transaction unfinished and redelivers it on the next launch → no lost
   purchase.
2. `verifyPurchase` failures that are transient (network, 5xx) leave the
   transaction unfinished; definitive failures (invalid signature, wrong
   bundle) finish it and log.
3. A local `processed_transactions` table prevents double UI handling within a
   session; correctness relies on the server's idempotency.

## 4. Backend verification (`verifyPurchase` Cloud Function)

Input: `transactionId` + signed transaction (StoreKit 2 JWS — expected in
`PurchaseDetails.verificationData.serverVerificationData`; to confirm on the
pinned plugin [Not tested]).

1. Verify the JWS signature chain against Apple root certificates
   (`@apple/app-store-server-library` `SignedDataVerifier`), or fetch
   `Get Transaction Info` from the **App Store Server API** with the
   transactionId. Check `bundleId`, `productId`, `environment`, `type =
   Consumable`, not revoked, and `appAccountToken` matches the caller.
2. In a Firestore transaction: if `iapTransactions/{transactionId}` exists →
   return the stored result (duplicate protection). Else write it, append ledger
   entry `source=iap, sourceRef=transactionId`, update wallet.
3. Return authoritative balances.

Environment handling: TestFlight and App Review purchases are **sandbox**. The
production backend must accept `environment=Sandbox` transactions (needed for
App Review) but can flag them; Sandbox grants in production are acceptable
because they come only from Apple-signed test transactions.

Refunds: `appStoreNotifications` endpoint (App Store Server Notifications V2)
handles `REFUND` / `REVOKE` → negative ledger entry
(`source=refund`). Policy for a resulting negative balance (block spending,
allow debt) to be decided in Phase 3.

Secrets: In-App Purchase key (`.p8`), key ID, issuer ID, bundle ID → **Secret
Manager**, read only by Functions. Never in the app or repo.

## 5. Sandbox testing

- No local StoreKit configuration testing (no Xcode on this Mac).
- Test through TestFlight builds (TestFlight purchases are free sandbox
  purchases) and/or Sandbox Apple Accounts created in App Store Connect.
- Test matrix: success; cancel; Ask to Buy pending → approve/decline; kill the
  app after payment before verification (redelivery); airplane mode at
  purchase; double tap; server down; refund via notification test; reinstall.

## 6. Manual configuration in App Store Connect [Manual]

1. **Paid Applications Agreement** active, with banking and tax forms (needed
   before IAP products load, including in sandbox). As an **individual**
   account, your legal name is shown as the seller.
2. Consider the **App Store Small Business Program** (reduced commission;
   enrolment is manual).
3. Bundle ID with In-App Purchase capability.
4. Create each consumable product (reference name, product ID, price tier,
   localized display name/description, review screenshot) — **after** the
   product list is approved; not now.
5. App Store Server Notifications V2 URL (production and sandbox) pointing to
   the `appStoreNotifications` function.
6. In-App Purchase key for the App Store Server API.
7. Sandbox tester accounts.
8. App Privacy label: purchases, identifiers (Firebase uid) — linked to user,
   not used for tracking.

## 7. Compliance notes

- Virtual currency must be bought only through IAP (no external links).
- Show what each pack contains before purchase; no randomized paid rewards.
- Consumables cannot be "restored" by StoreKit; balances are restored from the
  server account (see anonymous-account limitation in FIREBASE_ARCHITECTURE.md).
