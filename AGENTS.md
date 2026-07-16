# AshitaMCP Repository Context

This repository contains the read-only CatsEyeXI/Ashita MCP bridge.

Workspace layout:

Relative to the root `FinalFantasyXI` workspace directory:

- `FinalFantasyXI/` is the personal CatsEyeXI playthrough/docs repository.
- `ashitamcp/` is this repository: `EflfK/ashitamcp`.
- `ashitastreamdeck/` is the sibling Stream Deck/Ashita bridge repository.

Safety boundary:

- Keep this project read-only. The Ashita addon may query inventory, equipment,
  player state, party state, targets, recasts, spells, key items, visible
  entities, and chat logs for local display.
- Do not add command queuing, packet injection, input simulation, item movement,
  item use, buying, selling, unattended loops, or detection-evasion behavior.
- Before changing AshitaCore behavior, check the CatsEyeXI addon policy:
  `https://catseyexi.com/addon-policy`.

Repository shape:

- `ashitamcp/` is the Ashita addon loaded with `/addon load ashitamcp`.
- `src/AshitaMcp.Server/` is the .NET stdio MCP server.
- `install.ps1` copies the addon into the local CatsEyeXI Ashita addon folder
  and writes rollback files under `.local-backups/`.

When updating docs, use paths relative to this repository, not the old
`tools/ashitamcp` monorepo path.
