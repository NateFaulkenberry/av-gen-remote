# Style

Written for: the agent that builds the iPhone and iPad app. The screens are settled, approved on 1 January 2027; colours and type come from AV Gen itself.

- `AVGenColors.swift`, `AVGenType.swift`: put them into the app. `tokens.json`: the same values, with what each is for and the contrast they reach.
- `examples/`: the parts, dark and light. `../screens/`: whole screens.

## Who wins

| iOS wins | AV Gen's look wins |
|---|---|
| navigation, sheets, switches, menus, keyboards, Face ID, haptics, the system's colour for deleting | colours, cards, sliders, meters, status, the show screen |

## Colour

- Dark and light both, by the phone's setting. Always by name, never a typed value.
- `panel` is the screen, `card` a card on it, `line` the line round it. No shadows on cards.
- **`live` is the only red fill, and it means that a show is running.** `danger` is for the button that stops it. `error` is for a mark or an edge, not for a fill.
- One `primary` button on a screen at most.
- Green is "connected" and the meters. Colour never stands alone: there is a word or a shape with it.

## Type

| Name | Size | Font | For |
|---|---|---|---|
| `caption` | 15 | Inter Regular | notes, times, units, the line under a value |
| `body` | 17 | Inter Regular | everything else |
| `bodyStrong` | 17 | Inter SemiBold | names, headings of a card, the main button |
| `title` | 20 | Inter SemiBold | the title of a screen or sheet |
| `figure` | 26 | Inter SemiBold | the few numbers read from a distance |
| `value` | 16 | JetBrains Mono Regular | values, positions, clocks |

Sizes are the base for Dynamic Type; they grow with the phone's setting. Values use JetBrains Mono, so digits don't jump. At the largest sizes let rows break into two lines; never cut a project's name to less than its first 12 letters.

## Measures

4-point grid. Touch targets at least 44 points, the hold buttons 54. Cards: radius 10, 16 inside, 12 between. Buttons: radius 8. Respect the safe areas; nothing sits behind the tab bar without the fade.

## Parts

- **Slider:** the name on the left, the value on the right, the track under both. The whole 44-point row takes the finger, and a drag moves from where the value is: a touch never makes it jump. Held by somebody else: greyed, with one line, "Held at the Mac" or "Studio iPad is moving this" (the device's name). The pictures in `examples/` still have older words there; the screens are right.
- **Meter:** green on `track`, with a thin peak line. Up in 50 ms, down 22 dB a second. Empty when nothing plays.
- **Hold button:** fills from left to right while it is held, and empties when the finger lifts early. A light tap when it begins, a firm one when it is done.
- **Notice:** one line with a mark, edge in `warning` or `error`. At most one on a screen. First "Reconnecting", then "busy", then what the page itself has to say, such as "Keep the values? Answer at the Mac."
- **Failure screen:** the mark at 40 points, one sentence in `title`, one button. The words are in the hand-off, 2.3.
- **Status line:** project, the Mac, a dot and the connection's name. During a show: SHOW ON, the time, and a red line under it.
- **Messages tab: a dot, never a number**, on phone and iPad. The dot sits over the icon's corner and doesn't change the tab's width.
- **Old values** (connection lost): at 42 % opacity, all of them, with "Reconnecting. Last seen 8 s ago."
- **Hidden character** in a message: a small box with its name, in `warning`.

## Motion and access

- Nothing moves without a reason: a value, a meter, a hold, a sheet. With Reduce Motion on, sheets and changes only fade.
- VoiceOver: a slider says its name, value and who holds it; a meter says its name only and never speaks by itself; a hold button has its own action with a question before it.

## Words

Short and plain. Say what is so, then what to do. No exclamation marks, no "please", no "oops". Buttons are verbs: Open, Cancel, Save and switch. On the Mac's side it is "the Mac" or its name, never "the host" or "the server". The app is called "AV Gen", like the Mac app, so say "the Mac" when you mean the other side.

## Icons

AV Gen on the Mac uses Lucide. On the iPhone and iPad use SF Symbols:

| For | Lucide | SF Symbol |
|---|---|---|
| Show | radio | `dot.radiowaves.left.and.right` |
| Controls | sliders-horizontal | `slider.horizontal.3` |
| Set list | list-music | `music.note.list` |
| Orchestrator | sparkles | `sparkles` |
| Messages | message-square | `message` |
| Play, pause, stop | play, pause, square | `play`, `pause`, `stop` (outlined, not filled) |
| Wi-Fi, cable, VPN | wifi, cable, network | `wifi`, `cable.connector`, `network` |
| Bluetooth | bluetooth | `wave.3.right`. Apple has no Bluetooth symbol; the word always stands beside it |
| The projection | monitor | `display` |
| The Mac, another device | monitor, smartphone | `desktopcomputer`, `iphone`, `ipad` |
| Warning, good, bad | triangle, circle-check, circle-x | `exclamationmark.triangle`, `checkmark.circle`, `xmark.circle` |
| Expired, not allowed, unplugged | clock, ban, unplug | `clock`, `nosign`, `powerplug` |
| Face ID | scan-face | `faceid` |
| Code, paste | qr-code, clipboard-paste | `qrcode`, `doc.on.clipboard` |

This table follows the approved screens. All of these names exist on the Mac this was made on; check them against the oldest iOS you support.
