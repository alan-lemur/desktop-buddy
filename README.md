# Desktop Buddy

A tiny companion who lives in the corner of your Mac. Meet **Sprig**: a small apricot
gumdrop with big eyes, noodle arms and a springy sprout. He shares your workspace,
quietly reacts to what you're doing, and never asks for your attention.

- Dances after you've been typing for a while, and to music your Mac is playing (in time with the beat).
- Tilts his head and listens when people are talking; settles in with popcorn during longer videos.
- Notices your cursor, gets startled if it sneaks up on him, then gets curious.
- When you're away he looks around, stretches, yawns, sits down, swings his legs, and eventually naps.
- Drag him anywhere. Click him and he's happy. Otherwise, clicks pass straight through to your apps.
- Feed him snacks: carrots and other vegetables, fruit, and nuts. He catches them, eats them in
  three bites, and pats his tummy. Every companion has favourites, and gets full if you overdo it.
- Dress him up: 39 hats, from baseball caps and beanies to top hats, sombreros and a chef's hat.
- He matches what you're doing on your Mac: curled up asleep in Sleep Focus, headphones on for
  Do Not Disturb, typing on a laptop in Work Focus, reading in Reading Focus. There's also a
  20-minute **Locked In** study mode where he reads quietly and can't be interacted with.
- Start a timer or stopwatch and he holds up the clock. Near the end of a countdown he starts hopping
  on the seconds, faster and higher as zero gets close; when time's up the clock rings and he jumps
  around with it until you click him.

There are no buttons, notifications or text on the character. Everything is controlled from the menu bar.

## Companions

Pick one of 23 from the menu bar (**Companion ▸ …**). In the web version, use the picker. They all
respond to the same things (typing, music and its tempo, speech and video, the cursor,
inactivity, dragging and clicking), each in its own way.

| Companion | Personality and motion |
| --- | --- |
| **Sprig** (original) | Apricot gumdrop with a springy sprout. Balanced and cheerful. |
| **Alpaca** | Fluffy and gentle. Elastic neck that stretches up between beats and squashes on them, then lags behind the body and overshoots after hops; wool that jiggles with every move; floppy ears. |
| **Fluffy Balls** | Three creatures with their own physics, faces and habits: **Puff** (coral, energetic: bounces highest, starts climbs), **Mochi** (cream, calm: slower, content half-closed eyes, usually the one underneath) and **Bun** (blue, mischievous: sly smile, eyes up the others, starts bumps and chases). They stack and sometimes collapse (the bottom one squashes and strains under the weight), bump and roll apart, chase each other, leapfrog over whoever is in the way, cuddle, squabble over who sits on top, sleep in a pile, and dance in formations (in sync, in a wave, rotating in a circle, a three-high bouncing tower, and chaos). When carried they hang in a swinging chain, then tumble down when dropped. |
| **Lemur** | Energetic and fidgety. Striped tail on spring physics: sways when standing, swings with the dance, lags behind turns and spins, bounces with hops, curls when sitting, wraps around him to sleep. Scratches his head, does little hops, bounds when walking, clings and scrambles when carried. |
| **Snow Fox** | Graceful and reserved. Smaller hops, softer squash, flowing sway and rounded arm movement. Big fluffy physics tail that swishes and curls, twitching ears, and a curled-up "snowball" when sleeping, with the tail wrapped around. |

### The menagerie

Eighteen more companions, all built from one flexible rig (`CritterRig`) with their own parts
and personalities:

| Companion | What makes them them |
| --- | --- |
| **Dog** | Floppy ears that swing, a curly tail that wags fast when happy, tongue out when excited. Bouncy. |
| **Cat** | Pointy ears, whiskers, a long thin tail that swishes; graceful sway, smaller hops. |
| **Squirrel** | A huge bushy tail plume that flicks and swings; ear tufts; the jumpiest of the bunch. |
| **Hamster** | Round and low, stuffed cheek pouches, tiny arms and feet. |
| **Cow** | Black spots, little horns, pink muzzle, a tufted tail; calm and steady. |
| **Sheep** | Fluffy wool body and topknot, a bobbing puff tail. |
| **Donkey** | Very long ears that swing with every move, a dark mane, tufted tail; a bit stubborn (small hops). |
| **Yak** | Shaggy dark coat with a fringe, big curved horns; slow and heavy. |
| **Rabbit** | Long upright ears, twitchy whiskers, a puff tail and the biggest bunny hops. |
| **Bear** | Big, round ears and a light snout; easygoing. |
| **Elephant** | A swaying trunk, big ears that flap now and then, little tusks. |
| **Koala** | Huge fluffy ears, big dark nose, permanently a little sleepy. |
| **Deer** | Fawn spots, small antlers, a white puff tail; light on their feet. |
| **Raccoon** | Bandit mask and a ringed tail that swishes. |
| **Chicken** | Red comb and wattle, flappy wings, chicken feet, and a pecking head bob. |
| **Duck** | Yellow duckling with an orange bill, webbed feet and a big waddle. |
| **Owl** | Ear tufts, a facial disc, huge eyes and feathered wings. |
| **Fish** | A goldfish that swims in the air: it floats and bobs, paddles with its fins, and swishes its tail. |

Everyone does everything: dancing on the beat, popcorn, sleeping, the timer, being carried.

Design reference and per-character review sheets live in [`Assets/`](Assets/README.md).

## Hats

Pick a hat from the menu bar (**Hat ▸ …**, or **Surprise Me**) or the web version's Hat card.
Each companion keeps its own hat, so the dog can wear a cowboy hat while the cat keeps its beret.

| Group | Hats |
| --- | --- |
| Caps | Baseball cap, Snapback, Trucker hat, Dad hat, Fitted cap, Visor |
| Classic | Flat cap, Newsboy cap, Fedora, Panama hat, Trilby, Pork pie hat, Bowler hat, Top hat, Cloche hat, Deerstalker |
| Sun & Outdoors | Cowboy hat, Bucket hat, Boonie hat, Sun hat, Wide-brim hat, Sombrero, Straw hat, Safari hat |
| Cozy | Beanie, Beret, Ushanka, Aviator hat |
| Job & Sport | Graduation cap, Chef's hat, Hard hat, Helmet, Riding helmet, Sailor hat |
| Occasion & Tradition | Pilgrim hat, Fascinator, Turban, Fez, Kufi |

The sprout pokes out of the top of the hat. Hats stay on through everything: dancing, sleeping,
headphones, eating. They're drawn from shape data in `Rendering/HatData.swift`, which
`web/sync-hats.py` copies into the web version so both draw exactly the same hats.

## Modes and Focus

Your companion matches what you're up to (menu bar **Mode ▸ …**, or the web version's Mode card):

| Mode | What they do | Mac Focus that turns it on |
| --- | --- | --- |
| **Sleeping** | Lie down properly asleep, the way that animal sleeps: dogs, cats and the rest curl up with the head on the floor and the tail wrapped round, the alpaca folds its legs under, birds roost fluffed up, the fish settles on the floor, Sprig tips over onto his side. A click doesn't wake them. | Sleep |
| **Headphones** | Headphones on, bobbing to their own music. They ignore the cursor and the Mac's audio. | Do Not Disturb (and any other Focus without its own look: Personal, Gaming, Fitness, custom ones) |
| **Working** | Sit with a little laptop, typing in bursts and pausing to think. | Work |
| **Reading** | Nose in a book, turning the pages. | Reading |
| **Normal** | Their usual self. | No Focus on |

**Following your Focus (Mac):** macOS keeps the current Focus in a private file, so this needs
**Full Disk Access** (System Settings › Privacy & Security › Full Disk Access › + › Desktop Buddy,
then reopen it). Desktop Buddy reads only that one small file: which Focus is on, and its name.
Without the permission, pick a mode from the menu instead. **Mode ▸ Follow My Focus Mode** turns it
on or off. Notes: ad-hoc signed builds may need the permission switched off and on after an update,
and a Focus started by a schedule may not be detected (one you turn on yourself is).

**Locked In (for studying):** **Lock In for 20 Minutes…** (⌘L) starts a session: your companion reads
quietly and can't be clicked, dragged or fed until it's over. The time left shows in the menu bar.
Quitting doesn't end it early; there's an **End Locked In Early…** option with a "you've got this"
confirmation.

**Calm activity level:** on **Calm**, they're never startled, take longer to get curious, look at
the cursor less often, and turn toward it slowly and smoothly instead of snapping.

## Feeding

From the menu bar (**Feed ▸ …**, or **Surprise Snack** with ⌘F) or the web version's Feed card:

- **12 snacks**: carrot, broccoli, corn and lettuce; apple, banana, strawberry, watermelon and grapes;
  acorn, peanut and walnut.
- The snack drops into their hands, they eat it in **three bites** (you can see the bites taken out,
  and crumbs fly), then give a satisfied tummy pat. A snack wakes a sleeping companion and briefly
  interrupts the timer.
- **Favourites** (★ in the menu and on the web) get hearts, a blush and a happy hop: the rabbit and
  donkey love carrots, the squirrel nuts, the elephant bananas and peanuts, the koala lettuce, the
  chicken corn, and so on.
- **Full**: after five snacks in a row they shake their head and let the next one drop. It wears off at
  about one snack every two and a half minutes.
- The Fluffy Balls share theirs on the ground, taking turns nibbling.

## Timer & stopwatch

From the menu bar (**Timer & Stopwatch ▸ …**) or the web version's Timer card:

- **Countdown**: presets from 1 minute to 1 hour, or type your own (`7`, `7:30`, `1:15:00`, `90s`, `1h 20m`).
  Pause, resume, add a minute, or stop. The time also shows next to the menu bar icon.
- **Stopwatch**: counts up, with a little hop every full minute.
- **The character holds the clock** the whole time. In the final stretch (a quarter of the timer,
  8–60 s) they start hopping on the seconds: every two seconds, then every second, then twice a second
  for the last five. The Fluffy Balls carry it on Puff's head while the other two bounce.
- **When it ends** the clock rings and shakes and the character jumps around with it. Click the
  character (or Dismiss Alarm) to stop it, or Snooze 1 Minute. It gives up on its own after a minute.
- **Clock styles**: Alarm Clock (twin bells, a red wedge showing the time left), Digital (seven-segment
  readout), Kitchen Timer (a tomato whose dial turns) and Hourglass (sand runs down).
- **Alarm sounds**: Chimes, Ringing Bell, Beep Beep, Marimba and Birdsong. They're synthesized in code
  (no audio files), start gently and get louder over 12 seconds. Picking one plays a preview.
- The alarm is never mistaken for music: audio reactions ignore it while it rings.

## Requirements

- macOS 14.2 or later (system audio listening uses Core Audio process taps, added in 14.2)
- Swift 5.10+ toolchain. **Xcode is not required**; the Command Line Tools are enough.

## Build & run

```bash
cd DesktopBuddy
scripts/build-app.sh          # builds build/Desktop Buddy.app (release, ad-hoc signed)
open "build/Desktop Buddy.app"
```

The script compiles with SwiftPM, assembles the `.app` bundle (Info.plist, generated icon)
and ad-hoc signs it. Copy `build/Desktop Buddy.app` to `/Applications` to keep it.
Use `scripts/build-app.sh --debug` for a debug build.

Run it as the `.app`, not via `swift run`: macOS attaches privacy permissions to the
signed bundle and reads the permission explanation from its Info.plist.

### Tests

```bash
swift test
```

35 tests cover every character in every state, Fluffy Balls stacking / sleeping piles /
dance formations / carrying, tail motion and the alpaca's neck, plus the typing detector, behavior state machine (every major transition,
pause, hysteresis), animation blending/continuity, beat clock locking, renderer
hit-testing, and the audio analyzer on synthetic music, noise, silence and speech-like signals.

### Developer tools (built into the binary)

```bash
B=.build/release/DesktopBuddy
$B --render-gallery out.png          # contact sheet of every animation state
$B --render-sequence dance frames/   # PNG frames of one state over 3 s
$B --render-icon icon.png 512        # app icon artwork
$B --render-hats out.png sprig       # all 39 hats on one companion (or omit it for a mix)
$B --render-modes out.png dog cat    # companions in each mode (sleeping, headphones, work, reading)
$B --render-food out.png            # every snack, and companions mid-snack
$B --render-cast out.png dog cat     # companions (rows) across several states
$B --render-timer out.png            # every character with each clock style, hopping and ringing
open "build/Desktop Buddy.app" --args --start-timer 25s   # start a countdown at launch (or --start-stopwatch)
open "build/Desktop Buddy.app" --args --feed carrot       # give a snack at launch
$B --analyze some-audio-file.m4a     # print the audio analyzer's timeline for a file
```

Optional diagnostics (states and summary numbers only, never audio or keys):

```bash
defaults write app.desktopbuddy.DesktopBuddy debugLog -bool YES   # then relaunch
tail -f ~/Library/Logs/DesktopBuddy/debug.log
defaults delete app.desktopbuddy.DesktopBuddy debugLog            # turn it off again
```

## Menu bar

| Item | What it does |
| --- | --- |
| Sprig is … | Shows what he's currently doing |
| Show / Hide Companion | Hides the character and stops all sensing |
| Companion | Sprig, Alpaca, Fluffy Balls, Lemur, Snow Fox, and 18 more creatures |
| Hat | 39 hats in six groups, Surprise Me, or No Hat (each companion keeps its own) |
| Mode | Follow My Focus Mode, or pick Normal / Sleeping / Headphones / Working / Reading |
| Lock In for 20 Minutes… | A study session: they read quietly and can't be interacted with (⌘L) |
| Feed | Give a snack (vegetables, fruit, nuts, or Surprise Snack ⌘F); ★ marks favourites |
| Timer & Stopwatch | Start a countdown (presets or Custom…) or stopwatch; pause, +1 minute, stop; Clock Style; Alarm Sound |
| Stop Timer / Dismiss Alarm | Shown while a timer runs (⌘.) |
| Pause / Resume Reactions | He just idles calmly; audio capture stops (a timer still shows) |
| React to Music | Dance to music the Mac is playing |
| React to Speech & Movies | Listen to speech; popcorn during long videos |
| Let Them Wander | Occasional short strolls along the bottom of the screen |
| Animation Intensity | Calm / Normal / Lively (scales motion amplitude) |
| Size | Small (125 pt) / Medium (160 pt) / Large (200 pt) |
| Listening status | Whether audio analysis is running |
| Privacy & Permissions… | Explains data use; opens System Settings |
| Bring Companion Back to This Screen | Resets the position |

## Privacy & permissions

What I investigated, and what the app does:

| Need | macOS reality | What Desktop Buddy uses | Permission |
| --- | --- | --- | --- |
| Typing activity | Global key monitors (`NSEvent` global monitors, event taps) require **Accessibility** or **Input Monitoring** and expose key contents. | `CGEventSource.secondsSinceLastEventType(.keyDown)`: only *how long ago* a key was pressed. Polled at 10 Hz. | **None** |
| Inactivity | Same API with "any input". | Same. | None |
| Cursor position | `NSEvent.mouseLocation` is always available. | Polled at 10 Hz, plus per frame for click-through. | None |
| System audio | No public way to read system output without permission. ScreenCaptureKit needs *Screen Recording*. The microphone would hear the room, not the Mac. | **Core Audio process tap** (`CATapDescription`, macOS 14.2+): a private, output-only tap on the system mix. | **System Audio Recording** (Privacy & Security › Screen & System Audio Recording) |

- On first launch Sprig explains listening **before** macOS shows its prompt. "Not Now" turns off music and speech reactions.
- Audio is processed in memory on this Mac. Each ~43 ms frame becomes a few numbers (loudness, spectral flux, band ratios) and the samples are dropped. Only ~6 s of those *features* are kept. Nothing is recorded, saved, transcribed or sent anywhere. There is no networking code in the app.
- If permission is denied, capture delivers silence and Sprig simply never hears music. Typing, cursor, idle and drag behaviors all work without any permission.
- Capture runs only while Sprig is visible, not paused, and at least one audio reaction is on. It stops during system sleep.

## Architecture

```
Sources/
  BuddyCore/                 pure logic, no AppKit (unit-tested)
    Animation/
      Pose.swift             renderer-agnostic body parameters + blending
      AnimationClip.swift    clip protocol (pose = f(time, context))
      Clips.swift            idle, look-around, stretch, yawn, sit ×3, sleep, dance, listen,
                             popcorn, surprise, curious, happy, walk, carried, land
      Animator.swift         crossfade blend tree + "aliveness" overlays (blinks, saccades,
                             look-at, breathing, sprout spring) + BeatClock (PLL)
      Particles.swift        notes, Z's, kernels, hearts, !, ?, sparkles
    Behavior/
      BuddyState.swift       states and one-shot durations
      BehaviorEngine.swift   priority state machine with hysteresis/cooldowns
    Sensing/TypingDetector.swift   sustained-typing detection from idle times
    Audio/
      AudioAnalyzer.swift    FFT features, tempo (onset autocorrelation), beat phase,
                             music/speech scores (Accelerate/vDSP)
      AudioScene.swift       the only thing that leaves the analyzer
    Rendering/
      CharacterRig.swift       protocol for a selectable character (secondary motion + drawing) and the catalog
      RigKit.swift             shared drawing (fluffy outlines, eyes, mouths) and physics (springs, tail chains)
      SprigRenderer.swift      the original character (CoreGraphics vectors)
      AnimalRigs.swift         Alpaca, Lemur and Snow Fox
      FluffyBallsRig.swift     three-creature group: physics, collisions, choreography, personalities
  DesktopBuddy/              the macOS app
    App/        main, AppDelegate (lifecycle, sleep/wake, displays), Settings, menu bar, InputActivity, DebugLog
    Window/     BuddyPanel (borderless floating panel), CharacterView, BuddyController
    Audio/      SystemAudioTap (Core Audio process tap), AudioListener
    Tools/      offline render + analyze tools
```

**Two independent loops.** A 10 Hz timer samples the world and runs the behavior
engine. A display link (15–30 fps) advances the animator and draws. Behavior never
touches poses, and animation never decides behavior.

**Adding a character.** Implement `CharacterRig` (update secondary motion, draw a `Pose`,
hit-test, particle anchors), add a case to `CharacterID` and `CharacterCatalog`, and it
appears in the menu. Clips and behaviors are shared and don't change. A rig can reinterpret
the shared pose (the fox damps it, the lemur exaggerates it) or ignore it entirely and
choreograph its own group from the behavior state (the Fluffy Balls). To change how a
state *moves*, edit its clip or map the state to a different clip in `ClipLibrary`.

**Adding a behavior** (e.g. celebrating, reading, time-of-day moods): add a `BuddyState`,
write a clip, map it in `ClipLibrary`, and add a rule at the right priority in
`BehaviorEngine.decide`. New perception (notifications, frontmost app, clock) goes into `Perception`.

### How the audio analysis works

1. Downmix to mono, decimate to ~12 kHz, 512-point FFT every 256 samples (~47 frames/s).
2. Per frame: RMS, log-magnitude spectral flux (onset strength, with low frequencies emphasized),
   speech-band ratio (300–3400 Hz), bass ratio, spectral flatness.
3. Every 0.25 s: autocorrelate ~6 s of onset envelope over 55–190 BPM on a fractional-lag
   grid, with a tempo prior around 120 BPM and a reward for periodicity at 2× the lag.
   A comb filter finds beat phase. Rhythmicity is the peak's prominence over the median.
4. **Music** requires a steady beat; **speech** is high envelope variation, pauses,
   speech-band energy and weak periodicity; steady noise is suppressed by spectral flatness.
   Scores are smoothed and classified with hysteresis.
5. The animator's `BeatClock` is phase-locked to the detected beat, so dance moves land on
   beats without stuttering when the estimate wobbles. Tempos are folded into 70–165 BPM.
   Slow or low-energy songs get gentle swaying; energetic ones get bounces, pumps, shuffles,
   twists and the occasional spin.

Measured on test clips: 128 BPM and 72 BPM songs detected as music at the correct tempo
within ~8 s; steady noise stays "other"; synthesized TTS speech is classified as speech.

## Performance

Rendering is CPU CoreGraphics into a small set of rotating bitmaps, handed to the layer
as finished images in the display's color space. Only the region around the character
is cleared and redrawn. Frames whose pose would look identical (< 0.4 pt change) are
skipped. Calm states run at 24 fps (sleep 15), active ones at 30.

Measured on Apple Silicon (Medium size, Retina): about 2–4% of one core while idle,
5–8% while you play with him or he dances, ~20 MB of memory. Drawing stops when the
window is fully covered, during display sleep, and when hidden.

## Known limitations

- **Typing detection** is "time since last key press". It can't tell typing a document
  from gaming with WASD (both count as typing). It never knows which keys were pressed.
- **Audio classification is heuristic.** Spoken word over a strong beat counts as music.
  Rhythmic non-music (a ticking clock, a game's looping SFX) can occasionally read as
  music. A cappella or beatless ambient music is treated as "other".
- "Watching something" (popcorn) means ~75 s of continuous non-music program audio, so
  long podcasts also count.
- The audio permission state can't be queried. If access is denied, the app just hears silence.
- The ad-hoc signature changes every build, so **macOS may ask for audio permission again
  after you rebuild**. A Developer ID signature fixes this.
- Rendering is CPU-based. A GPU (CAShapeLayer/Metal) renderer would cut the active-state cost further.
- No launch-at-login option yet.
- Characters are procedural vector art based on the reference sheet, not the sheet's own
  pixels. They match its palette, proportions and expressions, but some poses differ (the
  alpaca stands upright rather than in a side-on four-legged view).
- Fluffy Balls stacking uses scripted climbs and perches rather than pure physics (round
  things can't balance on their own); bumps, chases, falls and collapses are fully simulated.

## Remaining development tasks

- Launch at login (`SMAppService.mainApp`).
- Developer ID signing + notarization for distribution; universal (arm64 + x86_64) build.
- GPU renderer (CAShapeLayer rig) to bring active-state CPU near zero.
- Future behaviors: reacting to notifications, celebrating finished tasks, reading when
  documents are frontmost, sleepiness during very long sessions, time-of-day moods,
  persistent personality traits.
- Optional on-device ML classifier (Sound Analysis framework) to sharpen music/speech detection.
- More sitting spots: perch on window title bars or the Dock edge.
- Settings for typing threshold and sleep timing; per-display position memory.
- Accessibility: Reduce Motion support (calm intensity automatically).

## Web version

`web/DesktopBuddy.html` is a single-file web edition with the same characters and behaviors. Open it in
any browser. In Chrome or Edge it can also pop the companion out into an always-on-top window
and listen through the microphone. Edit `web/sprig.html`, then run `python3 web/make-standalone.py`
to regenerate it (it also syncs the hat shapes from the Mac app).

## Credits

Built with the help of [Claude Code](https://claude.com/claude-code).

## License

[MIT](LICENSE)

