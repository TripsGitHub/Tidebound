# Vehicles

Files: `src/server/Rafts.lua`, `src/server/Vehicles.lua` (rigging, physics owner), `src/client/Vehicles.lua` (driving).

- Rafts: use a raft item at the shore, sit and sail. W/S speed, A/D turn. Rafts stop at the shore. One raft per player: launching another packs up the first. Log Raft speed 32 (120 HP), Sail Raft 42 (180 HP), Gilded Raft 54 (320 HP).
- Carts: storage on wheels for Wood, Stone, Silver, Gold. Speed 24/28/32/36, HP 350/500/650/800, holds 400/550/700/850 items. Carts stop at the sea. Lockable.
- The driver's client gets physics ownership and steers the movers itself.

Related: [[Building and gates]]
