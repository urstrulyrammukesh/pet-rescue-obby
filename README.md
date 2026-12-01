# 🐾 Pet Rescue Obby

![Pet Rescue Obby](store-art/thumbnail_1920x1080.png)

**▶ Play it on Roblox: <https://www.roblox.com/games/92687375362911/Pet-rescue-obby>**

A colourful, easy obstacle course for players of every age. Twelve cute pets are stuck at the end of twelve stages; reach each one to rescue it, and it follows you for the rest of the game.

My first Roblox game. The whole course is built from code when the server starts (no hand-placed parts), written in Luau.

## The stages

| # | Stage | What you do | Pet you rescue |
|---|-------|-------------|----------------|
| 1 | Stepping stones | hop across yellow stones | 🐶 Puppy |
| 2 | Slime path | walk a zig-zag pink path over green slime | 🐱 Kitten |
| 3 | Moving platforms | ride blue platforms that slide side to side | 🐰 Bunny |
| 4 | Fading tiles | purple tiles fade away after you step on them | 🐼 Panda |
| 5 | Spinning bar | jump over the red bar as it sweeps round | 🐥 Duckling |
| 6 | Jump pad | the glowing blue pad throws you up to a ledge | 🐷 Piglet |
| 7 | Ladder | climb the orange ladder | 🐧 Penguin |
| 8 | Sky stairs | jump up the floating stairs (big steps, close together) | 🐻 Polar Bear |
| 9 | Snowball slope ❄️ | walk uphill while snowballs roll down three lanes: step into a free lane | 🐉 Baby Dragon |
| 10 | Lava pulse 🌋 | cross three bridges while the lava is low | 👽 Alien Pup |
| 11 | Moon zone 🌙 | low gravity: huge jumps between floating moon rocks | 🦉 Owl |
| 12 | Dark cave 🔦 | it goes dark and your torch lights the narrow path | 🌟 Golden Puppy |

Also in the game:
- checkpoints: fall in the slime and you come back at your last stage;
- rescued pets hop along behind you in a line, and you can **give each pet a name** (checked by Roblox's text filter before anyone sees it);
- **36 coins** spread over the stages (some in tricky spots: inside the spinning bar's circle, in the air above the jump pad, up the ladder);
- a **Pet Shop** where coins buy skins for all your pets: Rainbow 🌈 (50), Neon ⚡ (100), Galaxy 🌌 (200), All Gold ✨ (400);
- a **daily reward**: 10 coins on day 1 of a streak up to 100 on day 7;
- **pet powers**: the Bunny lets you jump higher, the Duckling saves you once every life (it puts you back on the last safe ground), and the Golden Puppy gives you a double jump;
- **Hard Mode** 💀 (unlocks after your first finish): you only restart at checkpoints 1, 4, 7 and 10, and coins count double;
- **leaderboards** at the start: the 10 fastest finishes, one board for normal and one for Hard Mode (they fill up in the live game);
- **badges** for the first pet, finishing with all pets, finishing in under 3 minutes, finishing without falling, and finishing in Hard Mode (add the badge ids in `BADGES` at the top of the server script);
- **sounds and music** (coins, checkpoints, rescues, jump pad, shop, finish) with a mute button;
- a speedrun timer, best time, stage and pet count on the leaderboard;
- confetti, pop-up messages and a **Play again** button at the finish;
- progress saving with DataStores (stage, pets, best times, coins, skins, pet names, daily streak, Hard Mode unlock) (once the game is published, see below). If loading a player's progress fails, the game does not save over it, so a short Roblox outage can't wipe anyone's stages or pets.

## How to open it

1. Install **Roblox Studio** (free) from <https://create.roblox.com/> and sign in.
2. In Studio: **File → Open from File…** and choose `PetRescueObby.rbxlx`.
3. Press **Play** (F5). The course is built automatically when the game starts.

To publish: **File → Publish to Roblox**. To let it save progress, open **Game Settings → Security** and turn on **Enable Studio Access to API Services** (saving works in the published game without this; the setting is only for testing saving inside Studio).

## Project layout

```
src/server/PetRescueServer.server.luau   builds the course, checkpoints, pets, timer, saving
src/client/PetRescueClient.client.luau   HUD, messages, confetti, Play again, jump pads
build.py                                 makes PetRescueObby.rbxlx from the two scripts
tools/check_luau.py                      quick block/bracket check of the scripts
store-art/                               game thumbnail (1920×1080) and icon (512×512)
```

After editing a script, run `python3 build.py` and reopen the place file. (If you later use Rojo, the `src` file names already follow its `.server.luau` / `.client.luau` convention.)

## Easy things to change

- **Difficulty:** gaps and sizes are in the `stage...` functions in the server script; `speed = 1.1` is the spinning bar's speed; `Vector3.new(0, 95, 28)` is the jump pad's push.
- **Pets:** the `PETS` list at the top of the server script (name, emoji, colours). Add a pet and a stage to make the course longer.
- **Colours:** the `C` table at the top of the server script.
- **Shop and rewards:** `SKINS` and `DAILY_REWARDS` near the top of the server script; coins are placed with `coin(x, y, z)` inside each `stage...` function.
- **Sounds:** the `SOUNDS` table and `MUSIC` at the top of the player script (Roblox audio asset ids; an empty string turns a sound off).
