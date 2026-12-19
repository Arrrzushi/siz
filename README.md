<p align="center">
  <a href="https://siz-flat.web.app">
    <picture>
      <source media="(max-width: 600px)" srcset="docs/hero-tall.svg">
      <img src="docs/hero.svg" width="830" alt="SIZ in letter magnets on a pistachio green fridge door. Receipts, notes, stickers and chore magnets land on it one by one and swing until they are still.">
    </picture>
  </a>
</p>

<h1 align="center">SIZ</h1>

<p align="center">The fridge door your flat shares: split bills, take turns with chores and keep one shopping list.</p>

<p align="center"><b><a href="https://siz-flat.web.app">Try it in your browser</a></b> or <a href="https://siz-flat.web.app/?sample">look round a sample flat</a></p>

<p align="center">Aanya, Kabir, Meera and Rohan are made up. Their November is not unusual.</p>

<p align="center"><img src="docs/day-01.svg" width="250" alt="A till slip: Sunday 1 November"></p>
<h3 align="center">A bare door</h3>
<p align="center">Four people move in. They give the flat a name, and it lands on the fridge in magnets.</p>
<p align="center">
  <img src="docs/name.webp" width="300" alt="Shanti is typed on a phone. Each letter drops onto the fridge as a magnet, then the door changes colour.">
  <img src="docs/bare.webp" width="300" alt="The new door with one note on it: you are all square, no bills yet.">
</p>

<p align="center"><img src="docs/day-06.svg" width="250" alt="A till slip: Friday 6 November"></p>
<h3 align="center">Momos</h3>
<p align="center">Aanya types "Momos 600 with Kabir", like a text to a friend. It prints letter by letter, and the receipt goes up on the door.</p>
<p align="center">
  <img src="docs/till.webp" width="300" alt="The line is typed into a small till. A receipt prints above it, splits 600 rupees between two people and lands on the fridge.">
</p>

<p align="center"><img src="docs/day-13.svg" width="250" alt="A till slip: Friday 13 November"></p>
<h3 align="center">Whose turn is it?</h3>
<p align="center">Chores are magnets. Do one, flip it over. The next turn goes to whoever has done the least lately.<br>Shopping is inside. Pull the handle and the light comes on.</p>
<p align="center">
  <img src="docs/chores.webp" width="300" alt="Bins, dishes and bathroom magnets flip over to a tick.">
  <img src="docs/open.webp" width="300" alt="The fridge door swings open on a lit shopping list. Milk, bread and coffee are ticked off and the door shuts.">
</p>

<p align="center"><img src="docs/day-24.svg" width="250" alt="A till slip: Tuesday 24 November"></p>
<h3 align="center">Paid</h3>
<p align="center">Aanya pays Meera back for the fairy lights, pulls the stub, and it tears off and falls.<br>You can catch any paper in the middle of a swing. None of it is a recording.</p>
<p align="center">
  <img src="docs/tear.webp" width="300" alt="A receipt is torn along its dotted line. The stub falls away and the receipt swings back up.">
</p>

<p align="center"><img src="docs/day-30.svg" width="250" alt="A till slip: the month is over"></p>
<h3 align="center">November, in one receipt</h3>
<p align="center">A slip appears on the door. Tap it and the printer runs off what the flat spent, who paid, who cleaned, and who owes whom.</p>
<p align="center">
  <img src="docs/month.webp" width="300" alt="The printer runs off a long receipt for November: 61,567 rupees in 12 bills, a rosette for Kabir who did the most chores, and three payments to settle up.">
</p>

<h3 align="center">How fourteen IOUs become three payments</h3>
<p align="center">At the end of November five bills are still open. SIZ adds up what each person is owed, then looks for the fewest payments that clear it all. These are the real numbers from the receipt above.</p>
<p align="center">
  <picture>
    <source media="(max-width: 600px)" srcset="docs/settle-tall.svg">
    <img src="docs/settle.svg" width="830" alt="Two fridge doors. On the left, fourteen tangled strings between four name magnets. On the right, three arrows: Kabir pays Meera 573, Kabir pays Rohan 170.50 and Aanya pays Rohan 226.">
  </picture>
</p>

<p align="center"><i>Math is overrated. Trust the app.</i></p>

---

### Run it

You need Flutter 3.38 or newer. That is the whole setup: by default your flat stays on your device.

```sh
flutter pub get
flutter run
```

Built with Flutter and Dart, with the Android widget in Kotlin and Firestore for flats that share one door across phones. [How it works](docs/how-it-works.md) has the paper physics, the money, sharing, tests and the code layout.

<details>
<summary>What else is on the door</summary>

- Rent, Wi-Fi and other bills that come round go up by themselves.
- A flat holds up to eight people. Amounts are in rupees by default, and six other currencies are available.
- Eight door colours, four finishes, stickers, spare letters, notes and your own photos. Photos stay on your device, even in a shared flat.
- A plain list of the same bills, chores and shopping, with search, for when there are sixty receipts.
- An Android home screen widget that looks like your own fridge.
- On a laptop you get the whole kitchen.

![The laptop layout: the fridge, a page of bills taped to a pink tiled wall, and a receipt printer on the worktop](docs/laptop.png)

</details>

<details>
<summary>Good to know</summary>

- With a UPI ID saved, SIZ opens your bank app with the amount filled in. UPI does not report back, so SIZ asks you to confirm. It never marks a payment as paid by itself.
- There is no server to post the rent. The first phone opened on the day does it, and two phones at once still make one bill.
- The live site runs the shared version, where people join a flat with a code. A build of your own keeps the flat on your device, unless you connect your own Firebase project. [The steps are here](docs/how-it-works.md#sharing-a-flat-needs-your-own-firebase-project).

</details>

### Licence

MIT, see [LICENSE](LICENSE). The fonts are Bagel Fat One, Anek Latin, Anek Devanagari, Kalam and VT323, with Noto for other scripts on the web. Each is under the SIL Open Font License, with the licence texts in `assets/fonts`.
