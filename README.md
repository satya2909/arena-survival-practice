# Relay Yard

A small 3D arena survival game built in Godot as practice for Abyss.

## Play locally

Open `project.godot` in Godot 4.8 and press F5. Choose **Play Solo** or **Play with a Bot**. Move with **WASD** or the **arrow keys**. Your weapon fires at the nearest enemy in range. Survive **60 seconds** as enemies spawn faster. Select **Play again** or press Enter on the results screen to restart.

The game uses GDScript and the Compatibility renderer. All geometry is built from Godot primitives.

Eliminations drop purple XP shards. Move near them to collect them. On level-up, the run pauses while you choose power, fire rate, or movement speed. Click an upgrade or press **1**, **2**, or **3**.

In bot co-op, the purple teammate moves and fights on its own. Both fighters collect XP for the team. At level-up, the bot chooses its own upgrade and the run pauses while you choose yours. You win if either teammate survives all 60 seconds.

## Browser build

In Godot 4.8, open **Editor > Manage Export Templates** and install the matching templates. Open **Project > Export**, select **Web**, click **Export Project**, and save to `builds/web/index.html`.

Serve the export folder over HTTP. For a local check with Python installed, run this from the project directory and open http://127.0.0.1:8000/ in your browser.

```powershell
python -m http.server 8000 --bind 127.0.0.1 --directory builds/web
```

## Milestones

- [x] Fixed camera and movement in a bounded arena.
- [x] Chasers, one auto-firing weapon, and a 60-second run.
- [x] Health, timer, and elimination HUD with results and restart.
- [x] XP and upgrades.
- [x] Local co-op with a bot teammate.
- [ ] Online friend rooms.
- [x] Browser export preset.
- [ ] Browser playtest.
