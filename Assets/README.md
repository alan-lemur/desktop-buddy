# Character assets

The four new characters were designed from a concept sheet (kept locally in `Reference/`, not included in the repository).

The characters are not drawn from bitmap sprites. Each one is drawn procedurally in vector
code from a shared `Pose`, which is what makes smooth in-between motion and physics
possible (an elastic neck, jiggling wool, physics-driven tails, three creatures colliding).
A sprite sheet could only swap between fixed poses.

Each folder holds a `gallery.png`: every behavior state rendered from the current code, for
visual review against the reference. Regenerate them after art changes:

```bash
.build/release/DesktopBuddy --render-gallery Assets/Alpaca/gallery.png alpaca
```

| Folder | Character | Code (Mac) | Code (web) |
| --- | --- | --- | --- |
| Original | Sprig | `Rendering/SprigRenderer.swift` | `drawSprig` |
| Alpaca | Alpaca | `Rendering/AnimalRigs.swift` (`AlpacaRig`) | `AlpacaRig` |
| FluffyBalls | Mochi, Puff and Bun | `Rendering/FluffyBallsRig.swift` | `BallsRig` |
| Lemur | Lemur | `Rendering/AnimalRigs.swift` (`LemurRig`) | `LemurRig` |
| SnowFox | Snow Fox | `Rendering/AnimalRigs.swift` (`SnowFoxRig`) | `FoxRig` |
| Menagerie | Dog, Cat, Squirrel, Hamster, Cow, Sheep, Donkey, Yak, Rabbit, Bear, Elephant, Koala, Deer, Raccoon, Chicken, Duck, Owl, Fish | `Rendering/CritterRig.swift` + recipes in `Rendering/Critters.swift` | `CritterRig` + `critterSpec` |

The Menagerie folder has three `cast-*.png` sheets (each creature idle, happy, dancing, sitting,
sleeping, with popcorn, holding the timer and being carried):

```bash
.build/release/DesktopBuddy --render-cast Assets/Menagerie/cast-1.png dog cat squirrel hamster cow sheep
```

`Food/sheet.png` shows all twelve snacks and several companions through a snack (catch, bites,
chewing, tummy pat, and a "too full" refusal): `.build/release/DesktopBuddy --render-food Assets/Food/sheet.png`.

`Modes/modes-*.png` show every companion in each mode (lying-down sleep, headphones, work, reading
and a page turn): `.build/release/DesktopBuddy --render-modes Assets/Modes/modes-1.png sprig alpaca`.

`Hats/all-hats-*.png` show all 39 hats (on Sprig, and on a mix of companions):
`.build/release/DesktopBuddy --render-hats Assets/Hats/all-hats-sprig.png sprig`.
