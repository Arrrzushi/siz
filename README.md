# SIZ

The fridge door your flat shares: split bills, take turns with chores and keep one shopping list.

<img src="docs/fridge.png" width="340" alt="A pistachio green fridge door with the name Shanti in letter magnets, three till receipts, a note saying what you are owed, and chore magnets">

Math is overrated. Trust the app.

## What it does

- **Bills** go up as till receipts on magnets. Split them equally, by exact amounts, by percent or by shares. Drag them around, tap one to read it.
- **Settling up** tears your stub off the receipt. The stub falls, the bill is paid, and you can put it back if you tore too soon.
- **Settle up** works out the fewest payments that clear every debt in the flat. With a UPI ID saved, it opens your bank app with the amount filled in. UPI does not report back, so SIZ asks you to confirm and never marks a payment as paid by itself.
- **Chores** are magnets you flip when they are done. The next turn goes to whoever has put in the least effort lately, not just the next name on a list.
- **Shopping** is inside. Pull the handle, and the light comes on.
- **An orderly list** of the same bills, chores and shopping, with search and filters, for when there are sixty receipts and you need one.
- **An Android home screen widget**, drawn natively in Kotlin as a smaller version of your own fridge.

A flat holds up to eight people. Amounts are in rupees by default, with Indian digit grouping, and six other currencies are available.

## How the interesting part works

### Paper and magnets

Each receipt is drawn once to a texture, then stretched over a mesh of 20 rows that hangs from its magnet. While you drag it, the sheet is a damped pendulum: the pin follows your finger through a spring, the paper swings from it, and a second spring bends the lower end so it trails behind. The bottom edge curls off the door, and the shading and shadow come from that same curve. Nothing is a recorded animation, so you can catch a receipt halfway through a swing.

Tearing cuts the mesh at the perforation. The tear runs across as you pull, the torn edge is generated per bill, and the stub falls under gravity.

Physics stops as soon as everything is at rest, so a still fridge costs nothing. With reduced motion switched on, things move straight to where they are going.

<img src="docs/tear.png" width="340" alt="A grocery receipt being torn along its perforation, with the stub coming away">

The code is in `lib/fridge`.

### Money

Everything is counted in whole paise. There are no doubles in the bill engine. If a bill does not divide evenly, the spare paise go to the largest remainders, and ties rotate from bill to bill so the same person is not always a paisa worse off.

Fewest payments is a harder problem than it looks. Paying the biggest debt to the biggest creditor is quick but can need more transfers than necessary. SIZ looks for the largest number of groups that cancel out among themselves, because each such group saves one payment. With eight people that is at most 256 subsets, so it is solved exactly. Above twelve open balances it falls back to the quick method.

The code is in `lib/engine`, in plain Dart with no Flutter imports.

<img src="docs/open.png" width="340" alt="The fridge door open on a lit shopping list, with bought food on the shelves and dashed outlines for what is missing">

![The laptop layout, with the fridge on the left and the same bills as a list on the right](docs/laptop.png)

## Run it

You need Flutter 3.38 or newer.

```sh
flutter pub get
flutter run
```

That is the whole setup. By default the flat is stored on your device and nothing leaves it. To look around first, choose "Look round a sample flat" on the first screen, or add `?sample` to the address on the web. The people in it are made up.

For the web, with fonts and the renderer served from your own build:

```sh
flutter build web --release --no-web-resources-cdn
```

For an Android debug build:

```sh
flutter build apk --debug
```

## Sharing a flat needs your own Firebase project

Several phones can share one fridge live through Firestore. Invites, by code or QR, only work in this mode.

1. Create a Firebase project, turn on anonymous sign-in and create a Firestore database.
2. Publish the rules with `firebase deploy --only firestore:rules --project your-project-id`.
3. Pass the project settings when you build:

```sh
flutter run \
  --dart-define=BACKEND=firebase \
  --dart-define=FIREBASE_API_KEY=... \
  --dart-define=FIREBASE_APP_ID=... \
  --dart-define=FIREBASE_PROJECT_ID=... \
  --dart-define=FIREBASE_SENDER_ID=...
```

No keys are stored in this repository.

`firestore.rules` keeps a flat private to the people in it. An invite can only be made by someone who lives there, lasts three days, cannot be listed or edited, and lets a newcomer add themselves and nobody else.

## Tests

```sh
flutter test
```

This covers the splitting, settling and rota logic, the store, and the main screens at phone, large text and laptop sizes.

The Firestore rules are tested against the local emulator, which needs Java 21 or newer. It never touches a real project:

```sh
firebase emulators:exec --only firestore --project demo-siz \
  "node --test test/rules/rules.test.mjs"
```

## Where things are

- `lib/engine` has the money, splitting, settle up, chore rota, UPI and invite code logic.
- `lib/data` has the repository interface, the on-device version, the Firebase version and the sample flat.
- `lib/state` has `FlatStore`, the one thing the screens talk to, handed down with Provider.
- `lib/fridge` has the door, the paper and magnet physics, the tear, the shelves inside and all the drawings.
- `lib/screens` and `lib/widgets` have the plainer pages and the controls they share.
- `android/app/src/main/kotlin` has the home screen widget.
- `tool/make_icons.dart` draws the app icons from the same cat as the app.

## Licence

MIT. The fonts are Bagel Fat One, Anek Latin, Anek Devanagari, Kalam and VT323, each under the SIL Open Font License, with the licence texts in `assets/fonts`.
