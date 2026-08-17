# AshitaMCP

Read-only MCP bridge for asking AI clients about local CatsEyeXI/Ashita game state.

This v1 intentionally has no web UI and no in-game action surface:

- `ashitamcp/` is an Ashita addon that listens only on `127.0.0.1:19771` and exposes read-only JSON endpoints.
- `src/AshitaMcp.Server/` is a C#/.NET stdio MCP server that calls those endpoints only when an MCP tool is invoked.

The addon does not call `QueueCommand`, inject packets, feed input, move inventory, use items, buy items, sell items, or automate gameplay.

The addon keeps a tiny local listener alive, but it does not poll inventory or player state. AshitaCore memory is read only when something calls a local endpoint.

## Local Endpoint Contract

```text
http://127.0.0.1:19771/status
http://127.0.0.1:19771/inventory
http://127.0.0.1:19771/inventory-summary
http://127.0.0.1:19771/player
http://127.0.0.1:19771/home-point-state
http://127.0.0.1:19771/survival-guide-state
http://127.0.0.1:19771/runic-portal-state
http://127.0.0.1:19771/wallet
http://127.0.0.1:19771/currency-state
http://127.0.0.1:19771/records-of-eminence-state
http://127.0.0.1:19771/records-of-eminence-objectives
http://127.0.0.1:19771/key-items
http://127.0.0.1:19771/game-state
http://127.0.0.1:19771/position-state
http://127.0.0.1:19771/mission-state
http://127.0.0.1:19771/target-state
http://127.0.0.1:19771/party-state
http://127.0.0.1:19771/buffs-and-recasts
http://127.0.0.1:19771/known-spells-abilities
http://127.0.0.1:19771/resource-lookup
http://127.0.0.1:19771/equipment-state
http://127.0.0.1:19771/visible-entities
http://127.0.0.1:19771/chat-log-tail
```

Override the endpoint used by the C# MCP server when needed:

```text
ASHITAMCP_BASE_URL=http://127.0.0.1:19771
```

The inventory response schema is stable for v1:

```json
{
  "schema": 1,
  "capturedAt": "2026-07-15T20:00:00Z",
  "character": "Eflfk",
  "containers": [
    {
      "id": 0,
      "name": "Inventory",
      "max": 80,
      "count": 12,
      "items": [
        {
          "slot": 1,
          "id": 536,
          "index": 1234,
          "name": "fire crystal",
          "count": 12,
          "flags": 0,
          "price": 0
        }
      ]
    }
  ]
}
```

## Install Addon

From this folder:

```powershell
.\install.ps1
```

In game:

```text
/addon load ashitamcp
/amcp status
```

Manual endpoint checks:

```powershell
Invoke-RestMethod http://127.0.0.1:19771/status
Invoke-RestMethod http://127.0.0.1:19771/inventory
Invoke-RestMethod 'http://127.0.0.1:19771/inventory-summary?limit=250&duplicateLimit=100'
Invoke-RestMethod http://127.0.0.1:19771/player
Invoke-RestMethod http://127.0.0.1:19771/home-point-state
Invoke-RestMethod http://127.0.0.1:19771/survival-guide-state
Invoke-RestMethod http://127.0.0.1:19771/runic-portal-state
Invoke-RestMethod http://127.0.0.1:19771/wallet
Invoke-RestMethod http://127.0.0.1:19771/currency-state
Invoke-RestMethod 'http://127.0.0.1:19771/records-of-eminence-state?eventLimit=20'
Invoke-RestMethod 'http://127.0.0.1:19771/records-of-eminence-objectives?selectedOnly=true'
Invoke-RestMethod 'http://127.0.0.1:19771/records-of-eminence-objectives?ids=1,2,932'
Invoke-RestMethod 'http://127.0.0.1:19771/records-of-eminence-objectives?completedOnly=true&limit=500'
Invoke-RestMethod 'http://127.0.0.1:19771/key-items?names=Rhapsody%20in%20White,Chocobo%20license'
Invoke-RestMethod http://127.0.0.1:19771/game-state
Invoke-RestMethod http://127.0.0.1:19771/position-state
Invoke-RestMethod http://127.0.0.1:19771/mission-state
Invoke-RestMethod http://127.0.0.1:19771/target-state
Invoke-RestMethod http://127.0.0.1:19771/party-state
Invoke-RestMethod http://127.0.0.1:19771/buffs-and-recasts
Invoke-RestMethod 'http://127.0.0.1:19771/known-spells-abilities?spells=Sneak,Invisible,Warp'
Invoke-RestMethod 'http://127.0.0.1:19771/resource-lookup?type=item&id=4096'
Invoke-RestMethod 'http://127.0.0.1:19771/resource-lookup?type=spell&name=Utsusemi%3A%20Ichi'
Invoke-RestMethod 'http://127.0.0.1:19771/resource-lookup?type=status&name=haste&limit=10'
Invoke-RestMethod http://127.0.0.1:19771/equipment-state
Invoke-RestMethod 'http://127.0.0.1:19771/visible-entities?maxDistance=50&limit=25'
Invoke-RestMethod 'http://127.0.0.1:19771/chat-log-tail?lines=25'
```

## Run MCP Server Manually

From this repository:

```powershell
dotnet run --project .\src\AshitaMcp.Server\AshitaMcp.Server.csproj
```

The process speaks MCP over stdio. Logs go to stderr so stdout remains reserved for MCP protocol messages.

## MCP Tools

- `bridge_status` - checks the local Ashita endpoint without reading inventory.
- `inventory_list` - lists all inventory items, optionally scoped to one container.
- `inventory_summary` - returns aggregate slot usage, item totals, and duplicate stacks.
- `inventory_search` - searches item names or numeric item ids.
- `inventory_count` - totals matching item stacks/counts.
- `inventory_get_item` - returns one item by container and slot.
- `player_state` - returns character, nation/rank, jobs, zone, and position.
- `home_point_state` - returns the configured death/respawn Home Point from
  AshitaCore plus named registered Home Point warp destinations decoded from
  AshitaCore's read-only registration masks. The response also includes the raw
  mask bytes and any set registration bits that do not have a known name.
- `survival_guide_state` - returns named registered Survival Guide travel-book
  destinations decoded from bytes 16-31 of AshitaCore's read-only travel
  registration masks, plus the raw Survival Guide mask and any unmapped set bits.
- `runic_portal_state` - returns staging-point registrations, including Nyzul
  Isle, after passively observing the normal Runic Portal menu in Aht Urhgan
  Whitegate's Chamber of Passage. It never opens or operates the menu.
- `wallet_state` - returns the current gil balance.
- `currency_state` - returns gil, directly readable point balances, currency-like inventory items, and passively observed CatsEyeXI currency entries.
- `records_of_eminence_state` - returns the selected RoE objectives and raw
  progress, the limited-time slot, completion-page coverage and flag count,
  Sparks, Unity Accolades, and recent RoE events. Objective names and targets
  are included after the normal client messages that contain them have been
  observed.
- `records_of_eminence_objectives` - queries specific RoE ids, selected
  objectives, or observed completed flags. It reports whether completion is
  known for each id so a missing completion packet is not mistaken for `false`.
- `position_state` - returns current zone, local position, heading, movement speed, and self entity state.
- `key_item_check` - checks explicit key item names or ids. Ownership is read
  from passively observed server key-item packets when available. If Ashita's
  key-item cache is unavailable and no packet has been observed yet, `has` is
  `null` rather than returning an unverified false negative.
- `game_state` - returns player state plus curated mission-relevant key items.
- `target_state` - returns current target/subtarget/focus target state.
- `party_state` - returns party/alliance HP/MP/TP, jobs, zones, and target indexes.
- `buffs_and_recasts` - returns active player buffs plus ability and spell recasts.
- `known_spells_abilities` - checks explicit spell, ability, weapon skill, trait, and pet command knowledge.
- `resource_lookup` - resolves local Ashita resource-table ids or names for items, spells, abilities, statuses/buffs, zones, and key items.
- `equipment_state` - returns equipped items by slot.
- `visible_entities` - returns nearby rendered entities with bounded distance and result count.
- `chat_log_tail` - returns recent local Ashita chat log lines for the current character.
- `mission_guides` - lists mission guides currently built into the server.
- `mission_state` - returns observed mission context, including the current
  Chains of Promathia mission resolved from the normal incoming mission packet.
- `mission_next_step` - suggests a conservative next mission step from live read-only state plus a built-in guide.

Mission guidance is intentionally confidence-gated. AshitaCore has no direct
mission-log getter, so the addon passively observes the normal incoming `0x056`
mission packet. Subtype `0xFFFF` provides the current Chains of Promathia value;
`/mission-state` resolves it to the greatest known mission DAT id less than or
equal to that value and also returns the raw value. This packet is normally sent
on zone-in, so after loading or reloading the addon, change zones once before
expecting mission data. It identifies the current mission, not the exact substep
or whether a particular NPC interaction has already happened. No packet is
requested or injected.

The initial built-in guide seed is Windurst Mission 2-1, `Lost for Words`, sourced from BG Wiki. Add more guides as plain data/code reviewable records; do not add any action-taking behavior.

`chat_log_tail` reads the local Ashita chat log file for the current character and date. It is useful for context, but it can include private tells, linkshell messages, party chat, and other local chat history. Treat it as sensitive local data and only expose this MCP server to trusted local clients.

`resource_lookup` reads only Ashita's local resource manager and string tables. It is useful for decoding raw ids from other endpoints, such as inventory item ids, buff/status ids, spell ids, ability ids, key item ids, and zone ids. Name lookups return bounded local matches and do not query wiki data, server state, market prices, mission variables, or any gameplay action surface. Fragment lookups default to bounded scans; exact id lookups are not scan-limited.

`currency_state` stays inside the same read-only boundary. It reads gil from the local inventory mirror, reads point balances only when AshitaCore exposes a direct player-memory getter, and aggregates physical currency-like items from inventory. CatsEyeXI's full Trove currency list is only returned after the client has passively received those server-provided entries from normal gameplay or another addon; AshitaMCP does not send the Trove currency request packet.

### Records of Eminence data boundary

RoE support is passive and evidence-gated:

- Incoming `0x111` packets provide up to 30 selected objective ids and their
  raw progress counters, plus the separate limited-time objective slot.
- Incoming `0x112` packets provide four completion-bit pages covering objective
  ids 0-4095. `completionDataComplete` is true only after all four pages have
  been seen since the addon loaded.
- Normal incoming RoE action messages identify the objective id. Their rendered
  client text is used to learn names and progress targets over time; unresolved
  ids remain in the response with a null name.
- Incoming `0x110`/`0x113` packets provide passively observed Sparks and Unity
  Accolades alongside the objective state.

AshitaMCP never sends RoE request, start, cancel, or claim packets. If it is
loaded after zoning, selected/completion data may initially be unavailable or
partial; zoning normally causes the server to send fresh RoE state. The client
does not expose a trustworthy complete list of objectives currently available
to undertake through these packets, so the API never labels an unselected
objective as available. This distinction is intentional for guide generation:
selected, progress, and observed completion are facts, while availability must
be confirmed from other evidence.

## Example MCP Client Config

Build first, then point the MCP client at the built DLL so no restore/build output can interfere with stdio protocol messages:

```powershell
dotnet build .\src\AshitaMcp.Server\AshitaMcp.Server.csproj
```

Use an absolute path from your own checkout. Relative to the root
`FinalFantasyXI` workspace directory, the built DLL is at:

```text
ashitamcp\src\AshitaMcp.Server\bin\Debug\net10.0\AshitaMcp.Server.dll
```

Example MCP client shape:

```json
{
  "mcpServers": {
    "ashitamcp": {
      "command": "dotnet",
      "args": [
        "<workspace-root>\\ashitamcp\\src\\AshitaMcp.Server\\bin\\Debug\\net10.0\\AshitaMcp.Server.dll"
      ]
    }
  }
}
```

For a published executable, point the MCP client at the `.exe` instead of `dotnet run`.

## Build

```powershell
dotnet build .\src\AshitaMcp.Server\AshitaMcp.Server.csproj
```

## Policy Boundary

This is intended to stay inside CatsEyeXI's information-display pattern: local read-only inventory querying that mirrors the same `GetInventory():GetContainerItem(...)` style used by approved addons such as `find`.

Strongly warn and stop before adding any behavior that could perform actions or be interpreted as automation, including command queuing, packet injection, input simulation, item movement, item use, buying, selling, unattended loops, or detection evasion.
