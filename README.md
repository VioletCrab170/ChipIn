# ChipIn

ChipIn swaps the physical money and chips at a card-game night for token money on everyone's phone. One phone hosts a table. The other phones join it over the local network, and every bet, pot and payout syncs live.

<img src="assets/logo/chipin_icon.png" width="96" alt="ChipIn logo">

## Features

- **Host a table**: set the table name, the game type, the currency, chips or cash, and how much money everyone starts with.
- **Game types**
  - *Poker*: one shared pot, a fold toggle, and awarding the pot to one winner or splitting it among several.
  - *Blackjack*: everyone plays against the house. The host settles each hand as Lose, Push, Win 1:1 or Blackjack 3:2, and the app tracks the house's profit or loss.
  - *Freeform*: any game. Players bet, pay each other and split the pot freely.
- **Money styles**: casino chips in standard colors, or banknotes in the chosen currency's real denominations.
- **Currencies**: BDT, USD, INR, EUR, GBP, PKR, NPR, AED, SAR, JPY, CAD, AUD. BDT, INR, PKR and NPR use lakh grouping (12,34,567).
- **Visuals**: tap chips or notes to build a bet, then watch them fly into the pot. The pot sits on a felt table with chip stacks, every player's balance updates live, and a win triggers a celebration animation.
- **Host tools**: start a new round (an unclaimed pot carries over), handle buy-ins and cash-outs, remove a player, and end the game to show the final standings.
- **Resilience**: a player who drops off Wi-Fi reconnects automatically to the same seat with the same balance.
- **Activity log**: every action has a timestamp.

## How the connection works

- The host phone runs a TCP server on port `47123` and is the single source of truth. Guests send intents, the host checks them against the rules (`lib/game/engine.dart`) and then broadcasts the full table state to everyone.
- Tables are discovered with mDNS/Bonjour (`_chipin._tcp`). If discovery is blocked, guests can type the host address shown in the lobby.
- All phones must be on the **same Wi-Fi** network or on the **host's mobile hotspot**. No internet connection is needed.
- Android and iPhone can play at the same table.

### Why not Bluetooth (yet)

No Bluetooth stack is shared between Android and iOS. Google Nearby Connections runs only on Android, and Apple MultipeerConnectivity runs only on iOS. A Bluetooth mode would therefore split the table by platform. A phone hotspot gives the same "no router" experience across both platforms. An Android-only Nearby transport could be added later behind the same `GameSession` interface.

## Design

ChipIn follows the Material 3 Expressive style:

- a vibrant color scheme built from a felt-green seed color
- heavy display type
- extra-large rounded corners, with pill shapes against scalloped "cookie" shapes
- buttons that change shape when pressed
- spring motion curves (`lib/core/theme.dart` → `Motion`)

The **logo** is a scalloped felt-green chip with a dashed rim and a coral inlay, with a "C" that a gold chip drops into ("chip in"). Source files are in `assets/logo/`, and the in-app painter is `lib/ui/widgets/logo.dart`.

## Project layout

```
lib/
  core/      theme (expressive tokens), currency + formatting, local profile
  game/      models (JSON-serialisable state) + pure rules engine
  net/       host/guest sessions over TCP, mDNS discovery
  ui/        screens (home, host setup, join, lobby, table, summary) + widgets
test/        engine + formatting tests
tool/        preview_main.dart – offline visual harness with a fake session
```

## Run

```powershell
flutter pub get
flutter test
flutter run            # on a phone
flutter build apk --release
```

To preview screens without a network:

```powershell
flutter run -d chrome -t tool/preview_main.dart
```

Then add `?s=home|setup|lobby|table|cash|bj|summary` to the URL, and `&dark=1` for dark mode.

iOS builds need a Mac with Xcode. `Info.plist` already declares the local network permission and the Bonjour service.
