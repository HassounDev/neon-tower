# NEON TOWER — App Store Connect In-App Purchase forms (step 3.8, A4)

**Status (2026-12-07): all nine complete** in App Store Connect (base country
France, EUR; all 175 regions; EN-US + FR localizations; review notes; review
screenshot of the Shop). State *Finaliser avant soumission* ("Prepare for
Submission"): the first in-app purchases are submitted with the next app
version. The review screenshot shows "Unavailable" packs and must be replaced
by one with real prices before App Review.

| Product | Apple ID |
|---|---|
| coins.small | 6843954595 |
| coins.medium | 6843956434 |
| coins.large | 6843958173 |
| gems.small | 6843959353 |
| gems.medium | 6843960728 |
| gems.large | 6843962099 |
| bundle.starter | 6843963190 |
| bundle.mega | 6843964166 |
| promo.weekend | 6843965099 |

Exact values to enter in App Store Connect › Neon Tower Stack › Monetization
› In-App Purchases. Ids and grants are final (D3, 2026-12-06) and match
`functions/src/catalog.json`. **Product ids are permanent**: once created
they can never be renamed or reused, even after deletion.

Common to all nine:

- Type: **Consumable**.
- Availability: all countries and regions.
- Price: the base-country price below. Apple derives the other storefronts;
  the app shows StoreKit's localized price and never hardcodes one.
- Review screenshot: one screenshot of the in-app Shop (taken on the iPhone
  from TestFlight), the same for all nine.
- Review notes: "Consumable currency pack for NEON TOWER (Coins / Gems are
  in-game currencies used for cosmetic skins and an optional Second Chance;
  never required to progress). Credited after server-side verification."

| Product ID | Reference name | Price | EN-US display name | EN-US description | FR display name | FR description |
|---|---|---|---|---|---|---|
| `com.allcomp.neontower.coins.small` | Coins S | 0.99 | 5,000 Coins | Coins for skins and Second Chances | 5 000 pièces | Des pièces pour skins et secondes chances |
| `com.allcomp.neontower.coins.medium` | Coins M | 2.99 | 15,000 Coins | Coins for skins and Second Chances | 15 000 pièces | Des pièces pour skins et secondes chances |
| `com.allcomp.neontower.coins.large` | Coins L | 6.99 | 40,000 Coins | Coins for skins and Second Chances | 40 000 pièces | Des pièces pour skins et secondes chances |
| `com.allcomp.neontower.gems.small` | Gems S | 1.99 | 50 Gems | Gems for premium skins and continues | 50 gemmes | Des gemmes pour skins premium et relances |
| `com.allcomp.neontower.gems.medium` | Gems M | 4.99 | 150 Gems | Gems for premium skins and continues | 150 gemmes | Des gemmes pour skins premium et relances |
| `com.allcomp.neontower.gems.large` | Gems L | 9.99 | 400 Gems | Gems for premium skins and continues | 400 gemmes | Des gemmes pour skins premium et relances |
| `com.allcomp.neontower.bundle.starter` | Starter Bundle | 2.99 | Starter Bundle | 10,000 Coins, 60 Gems and the Sunset skin | Pack de départ | 10 000 pièces, 60 gemmes, skin Crépuscule |
| `com.allcomp.neontower.bundle.mega` | Mega Bundle | 19.99 | Mega Bundle | 60,000 Coins and 500 Gems | Méga pack | 60 000 pièces et 500 gemmes |
| `com.allcomp.neontower.promo.weekend` | Weekend Offer | 4.99 | Weekend Offer | 20,000 Coins and 100 Gems | Offre du week-end | 20 000 pièces et 100 gemmes |

Limits respected: display name ≤ 30 characters, description ≤ 45.

Done 2026-12-07: Sandbox tester created (owner); App Store Server
Notifications **Sandbox URL** set to the dev function; dev Remote Config
`purchases_enabled = "true"` published (no new build needed: existing
TestFlight builds read it at launch, dev fetch interval 15 min).

After creation (rest of step 3.8):

1. App Store Server Notifications V2, Sandbox URL:
   `https://europe-west1-neon-tower-dev.cloudfunctions.net/appStoreNotifications`
   (App Information).
2. Sandbox tester account (owner, A6).
3. Dev Remote Config `purchases_enabled = "true"`, then the sandbox test
   matrix on TestFlight.
