# Midnight Dispatch

An original portrait pinball machine for Android, Windows, Linux, and macOS, built in Godot. Drop a quarter into a night-shift railway cabinet, clear the signals, and send a steel ball across the flyover. The quarter supply is unlimited. The game runs offline and has no ads or purchases.

[Download the APK and desktop builds](https://github.com/maccam912/pinball/releases/latest)

<img src="docs/midnight-dispatch.webp" alt="Midnight Dispatch running on Android in portrait" width="320">

## Play the machine

| Action | Touch | Keyboard |
| --- | --- | --- |
| Insert a quarter or use a replay credit | Tap the illuminated INSERT COIN or PLAY CREDIT sign on the backglass | Enter |
| Shoot | Tap the plunger at the lower right, or hold for power and release | Tap or hold Space |
| Flip or cradle | Hold the left or right half of the screen, independently | Left and Right arrows, or Z and / |
| Nudge | Tap the small center cabinet button | Up, N, or Space during play |
| Pause, read the rules, adjust sound, vibration, or 60/120 FPS | Tap the upper-right menu | Escape or P |

The backglass shows the score, match reel, lamp progress, and first-game flipper instructions. Each game has three balls. The initial save lasts 12 seconds from the moment the ball clears the shooter lane. A saved ball feeds and launches automatically with the bonus intact. Two nudges in four seconds trigger a warning. A third tilts the machine, drops the flippers, and forfeits that ball’s bonus.

* **Skill shot.** Release in the marked band and complete the outer loop on the plunge.
* **Signals.** Hit each of the three signal targets on the left. Eight full spinner turns clear one outstanding signal. The bank carries across balls.
* **Switchyard.** Cross the three wire rollovers below the pop bumpers. Tapping a flipper rotates the lit lanes. A full set increases the end-of-ball multiplier, up to 5×, and relights ball save for eight seconds.
* **Buffer stop.** Drive the captive steel ball into its sprung end switch for 750 points and 250 in the bonus bank.
* **Midnight Express.** Shoot the lit right ramp to jump the gap and start three-ball play. Keep two balls alive and repeat the ramp for escalating jackpots.
* **Match.** Watch the amber match reel slow to a stop on the backglass. Match the final two digits of your score to win a replay credit. The cabinet remembers your high score, credits, and settings locally.

## Table design and player feedback

Players of Pinball Deluxe praise the ability to read a table at a glance. They also describe frustrating straight-down-the-middle drains after the plunge. Midnight Dispatch uses a 38-degree player-side camera with gentle ball tracking. Wordless railway artwork surrounds the lit shot destinations, with open dark lanes and a fading trail for the ball. The camera keeps both flippers in view and widens for multiball. Its automated playthroughs exercise real plunges and flipper shots into the major features. [Pinball Deluxe player reviews](https://apps.apple.com/us/app/pinball-deluxe-reloaded/id1131040729?platform=ipad&see-all=reviews)

Pinball Arcade players single out recognizable mechanical sounds, working table features, and the ability to control the ball. Some report accidental tilt and awkward reaches on touchscreens. The flippers here respond on touch-down, each finger keeps its own flipper, and nudging uses a small dedicated button. The cabinet synthesizes separate sounds for solenoids, rubber, switches, the rolling ball, the wire return, and the replay knocker. [Pinball Arcade player reviews](https://apps.apple.com/us/app/pinball-arcade/id497189134?platform=iphone&see-all=reviews)

A Williams Pinball Android reviewer describes forceful slings sending balls directly toward outlanes and timed challenges interrupting longer shot sequences. Dispatch uses material-specific rebounds and lets players build towards multiball over a full game. [Williams Pinball Android player review](https://gamefaqs.gamespot.com/android/258773-williams-pinball/reviews/178291)

## Development

Open `project.godot` in Godot 4.7.2 and run the main scene. Install Git LFS before cloning to fetch the artwork, fonts, and original sound samples.

```sh
git lfs pull
godot --headless --editor --import
godot --headless --script res://tests/test_sim.gd
godot --headless --script res://tests/test_game.gd
godot --headless --script res://tests/test_touch.gd
godot --headless --script res://tests/test_budget.gd
```

The simulation uses fixed 240 Hz steps for moving flipper contacts, ball-to-ball collisions, switch closures, and the spring-loaded buffer stop. The ramp accounts for ascent and rollback, the jump tracks airborne elevation, and the elevated return can cross a ball traveling on the lower playfield. Godot renders the cabinet and mechanisms in 3D. Live play targets 120 FPS, with a 60 FPS cabinet option. Display refresh, GPU load, thermal limits, and system power settings affect the frame rate a phone can sustain.

## Releases

GitHub Actions checks pull requests and exports each revision pushed to main using Godot 4.7.2. It publishes a signed Android ARM APK, Linux x86-64 archive, Windows x86-64 ZIP, universal macOS ZIP, and SHA-256 checksums. Build numbers use the workflow run number multiplied by 1,000 plus the commit’s position in that push. The Android version code carries the same number as the release title. The publisher serializes updates to the latest-release pointer.

The release job uses encrypted repository secrets named `ANDROID_KEYSTORE_BASE64` and `ANDROID_KEY_PASSWORD`, with key alias `pinball`. The Android application ID is `dev.maccam912.midnightdispatch`. The macOS distribution is ad-hoc signed.

## Credits

The railway theme, playfield, sound design, and table rules were developed for Midnight Dispatch. The playfield illustration uses ImageGen. Young Serif, Courier Prime, IBM Plex Mono, and VT323 are distributed under the SIL Open Font License with their notices in [fonts](fonts). Godot is distributed under the [MIT license](https://godotengine.org/license/).
