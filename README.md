# Relay Yard

A small 3D arena survival game built in Godot as practice for Abyss.

## Play locally

Open `project.godot` in Godot 4.8 and press F5. Choose **Play Solo** or **Play with a Bot**. Move with **WASD** or the **arrow keys**. Your weapon fires at the nearest enemy in range. Survive **60 seconds** as enemies spawn faster. Select **Play again** or press Enter on the results screen to restart.

The game uses GDScript and the Compatibility renderer. All geometry is built from Godot primitives.

Eliminations drop purple XP shards. Move near them to collect them. On level-up, the run pauses while you choose power, fire rate, or movement speed. Click an upgrade or press **1**, **2**, or **3**.

In bot co-op, the purple teammate moves and fights on its own. Both fighters collect XP for the team. At level-up, the bot chooses its own upgrade and the run pauses while you choose yours. You win if either teammate survives all 60 seconds.

Press **C** or use the camera button to switch between **Tactical** and **Angled** views. In a friend room, each player can choose their own view.

## Play with a friend

Start the room server from the project directory with Godot 4.8:

```powershell
godot --headless --path . -- --serve --port 8910
```

Open **Play with a Friend** in two game windows and check the server address under **Connection settings**. Use `ws://127.0.0.1:8910` when both windows are on the server PC. On a LAN, use the server PC's reachable LAN address and port.

1. The host selects **Create room** and shares the server address and six-character code.
2. The friend enters the code and selects **Join room**.
3. The host selects **Start run** once both players are in the lobby.

Both players share XP and choose their own upgrades. At a level-up, the match waits up to eight seconds before granting Power to anyone who hasn't picked. Either surviving player can win the run.

### Browser invites over the internet

Host the exported game over HTTPS and run the Godot room server on a reachable host. Route `wss://your-game-host/relay-yard` to the room server through a reverse proxy with WebSocket upgrades enabled. The browser build defaults to that path on its own host. If the server uses a different host or path, open **Connection settings** and enter the full `wss://` address. **Copy invite link** includes both the address and room code. Friends can open it and select **Join room**.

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
- [x] Two-player friend rooms and shared survival matches.
- [ ] Public room server deployment and external playtest.
- [x] Browser export preset.
- [ ] Browser playtest.
