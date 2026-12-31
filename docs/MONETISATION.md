# Monetisation

Ads only, plus one purchase that removes them. Every puzzle stays free.

## In the app (iOS)

- Banner under the Today, Explore and Collection tabs. No ads on puzzle screens.
- Full-screen ad only after tapping the button on the solved card: from the third finished puzzle of a launch, then at most every third puzzle and three minutes.
- Non-personalised ads rated for general audiences, so no tracking prompt.
- "Remove ads" at the foot of Today and Collection: a non-consumable, `com.mohanpednekar.panchatarka.removeads`, with restore.
- Google's demo ad IDs only. The `PanchaTarka Public` scheme and Android have no ads or purchases.

## Left for the owner

1. AdMob: open the account, add the iOS app, create one banner and one interstitial unit, then replace the three IDs in `ios/project.yml`.
2. AdMob: set up the consent message for the EEA and UK; the app then needs the consent flow added before public release.
3. App Store Connect: accept the Paid Apps agreement and add bank and tax details.
4. App Store Connect: create the non-consumable with the product ID above and set its price.
5. App Store Connect: answer App Privacy for the Google Mobile Ads SDK and publish a privacy policy link.
6. Publish `app-ads.txt` on the developer website once the AdMob account exists.
