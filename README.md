# SIZ

The fridge door your flat shares: split bills, take turns with chores and keep one shopping list.

<img src="docs/fridge.png" width="340" alt="A pistachio green fridge door with the name Shanti in letter magnets, till receipts, a sticky note, a holiday photo, stickers and chore magnets">

Math is overrated. Trust the app.

## What it does

- **Type a bill the way you would text it.** "Momos 600 with Kabir" or "Blinkit 1246, Meera paid" prints as a till receipt while you type, and the receipt goes up on the fridge. Bills you add often are one tap away, and the long form is there for exact amounts, percents and shares.
- **Bills that come round** go up by themselves: rent, Wi-Fi, the maid. If the amount changes every month, a slip on the door asks for it instead.
- **Settling up** tears your stub off the receipt. The stub falls, the bill is paid, and you can put it back if you tore too soon.
- **Settle up** works out the fewest payments that clear every debt in the flat. With a UPI ID saved, it opens your bank app with the amount filled in. UPI does not report back, so SIZ asks you to confirm and never marks a payment as paid by itself. If somebody owes you, or a chore is late, it writes a kind nudge and you send it.
- **The month in one receipt.** When a month ends, a slip appears on the door. Open it and the printer runs off what the flat spent, where it went, who put the money down, who did the most chores, and who pays whom to finish. Save it or send it as a picture.
- **Chores** are magnets you flip when they are done. The next turn goes to whoever has put in the least effort lately, not just the next name on a list.
- **Shopping** is inside. Pull the handle, and the light comes on. Tick off the last thing and SIZ offers to make the bill, with what was bought printed on it.
- **The door is yours.** Eight colours and four finishes, stickers, spare letters, sticky notes to each other, and your own photos pinned up as prints. Drag anything anywhere. Photos stay on your device, even in a shared flat.
- **An orderly list** of the same bills, chores and shopping, with search and filters, for when there are sixty receipts and you need one.
- **An Android home screen widget**, drawn natively in Kotlin as a smaller version of your own fridge.

On a laptop it is the whole kitchen. The fridge stands at one end, the pages are taped to the tiles and the printer sits on the worktop.

![The laptop layout: the fridge, a page of bills taped to a pink tiled wall, and a receipt printer on a terrazzo worktop](docs/laptop.png)

A flat holds up to eight people. Amounts are in rupees by default, with Indian digit grouping, and six other currencies are available.

## How the interesting part works

### Paper and magnets

Each receipt is drawn once to a texture, then stretched over a mesh of 20 rows that hangs from its magnet. While you drag it, the sheet is a damped pendulum: the pin follows your finger through a spring, the paper swings from it, and a second spring bends the lower end so it trails behind. The bottom edge curls off the door, and the shading and shadow come from that same curve. Nothing is a recorded animation, so you can catch a receipt halfway through a swing.

Tearing cuts the mesh at the perforation. The tear runs across as you pull, the torn edge is generated per bill, and the stub falls under gravity.

Physics stops as soon as everything is at rest, so a still fridge costs nothing. With reduced motion switched on, things move straight to where they are going.

<img src="docs/tear.png" width="340" alt="A grocery receipt being torn along its perforation, with the stub coming away">

The code is in `lib/fridge`.

### One line into one bill

`lib/engine/quick_add.dart` reads the line. It takes the amount, who paid, who it is for, the day and whether it repeats, and what is left over is the name. It only believes names of people who live in the flat, and it underlines every part it understood, so you can see what it made of the line before you print it. It is a small hand-written reader, not a model, so it works offline and gives the same answer every time.

<img src="docs/till.png" width="340" alt="The till on a phone: a line reading Momos 600 with Kabir on a green display, with the receipt already printed above it">

### Bills that repeat

There is no server to post the rent. Whichever phone is opened first on the day does it. The bill's id is made from the repeat and the date, so if two phones do it at the same moment they write the same bill and not two. A repeat for the 31st lands on the last day of shorter months and goes back to the 31st after.

### The month receipt

It is drawn with the same code as the receipts on the door, at the size it will be shared. Every number comes from the bills and chores themselves, and the tests check that each way of cutting the month adds up to the same total.

<img src="docs/month.png" width="340" alt="A month end receipt for November with a cat at the top, the total the flat spent, and bars for rent, house help, groceries and eating out">

### Money

Everything is counted in whole paise. There are no doubles in the bill engine. If a bill does not divide evenly, the spare paise go to the largest remainders, and ties rotate from bill to bill so the same person is not always a paisa worse off.

Fewest payments is a harder problem than it looks. Paying the biggest debt to the biggest creditor is quick but can need more transfers than necessary. SIZ looks for the largest number of groups that cancel out among themselves, because each such group saves one payment. With eight people that is at most 256 subsets, so it is solved exactly. Above twelve open balances it falls back to the quick method.

The code is in `lib/engine`, in plain Dart with no Flutter imports.

<img src="docs/open.png" width="340" alt="The fridge door open on a lit shopping list, with bought food on the shelves and dashed outlines for what is missing">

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

The fonts for other scripts, such as Tamil or Bengali, are in the web build as well, so a name in another script never sends a request to Google. To refresh them after a Flutter upgrade, run `dart run tool/fetch_fallback_fonts.dart`. Chinese, Japanese and Korean are left out because of their size.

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

This covers the splitting, settling, rota, repeat and month logic, the line reader, the store, and the main screens at phone, large text and laptop sizes.

The Firestore rules are tested against the local emulator, which needs Java 21 or newer. It never touches a real project:

```sh
firebase emulators:exec --only firestore --project demo-siz \
  "node --test test/rules/rules.test.mjs"
```

## Where things are

- `lib/engine` has the money, splitting, settle up, chore rota, line reader, repeats, month report, UPI and invite code logic.
- `lib/data` has the repository interface, the on-device version, the Firebase version, the photos that stay on the device and the sample flat.
- `lib/state` has `FlatStore`, the one thing the screens talk to, handed down with Provider.
- `lib/fridge` has the door, the paper and magnet physics, the tear, the shelves inside and all the drawings.
- `lib/till` has the printer, the line you type on and the month receipt.
- `lib/door` has the stickers, notes and photos you dress the door with, and `lib/kitchen` the room around it on a laptop.
- `lib/platform` has sound, haptics, the photo picker, sharing and the widget.
- `lib/screens` and `lib/widgets` have the plainer pages and the controls they share.
- `android/app/src/main/kotlin` has the home screen widget.
- `tool/make_icons.dart` draws the app icons from the same cat as the app, and `tool/make_sounds.dart` makes every sound from scratch.

## Licence

MIT, see `LICENSE`. The fonts are Bagel Fat One, Anek Latin, Anek Devanagari, Kalam and VT323, with Noto for other scripts on the web. Each is under the SIL Open Font License, with the licence texts in `assets/fonts`.
