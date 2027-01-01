# Monetisation

Opt-in rewarded video only, plus one purchase that removes it. Every puzzle stays free.

## In the app (iOS)

- "Hint" beside each puzzle's tools makes one correct move and costs one Leaf.
- Leaves: a player starts with 10 and one grows back every hour, up to 10. Finishing a level’s daily five earns 2. With none left, a video can be chosen for 5; closing it early gives nothing. The balance is shared by all puzzles and saved on the device.
- No banners and no pop-up ads.
- Non-personalised ads rated for general audiences, so no tracking prompt.
- "Remove ads" at the foot of Today and Collection: a non-consumable, `com.mohanpednekar.panchatarka.removeads`, with restore. Buyers get hints free and unlimited.
- Google's demo ad IDs only. The `PanchaTarka Public` scheme and Android have no hints, ads or purchases.

## Left for the owner

1. AdMob: open the account, add the iOS app, create one rewarded unit, then replace the two IDs in `ios/project.yml`.
2. AdMob: set up the consent message for the EEA and UK; the app then needs the consent flow added before public release.
3. App Store Connect: accept the Paid Apps agreement and add bank and tax details.
4. App Store Connect: create the non-consumable with the product ID above and set its price.
5. App Store Connect: answer App Privacy for the Google Mobile Ads SDK and publish a privacy policy link.
6. Publish `app-ads.txt` on the developer website once the AdMob account exists.
