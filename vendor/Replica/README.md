# Replica (vendored)

- Source: https://github.com/MadStudioRoblox/Replica
- Commit: `9cae236aee840b1f436b6b1a63c76f4384e285b7` (2025-08-07)
- License: Apache-2.0 (see `LICENSE`)

Vendored because Replica is not published to Wally or the pesde registry. Files under `src/` are unmodified upstream copies; to update, replace them from a newer commit and change the hash above.

## Mounting

`ReplicaServer` and `ReplicaClient` require `game.ReplicatedStorage.ReplicaShared` by absolute path, so `default.project.json` mounts each piece at the location upstream expects:

| File | Mounted at |
|---|---|
| `src/ReplicatedStorage/ReplicaShared/` | `ReplicatedStorage.ReplicaShared` |
| `src/ReplicatedStorage/ReplicaClient.luau` | `ReplicatedStorage.ReplicaClient` |
| `src/ServerScriptService/ReplicaServer.luau` | `ServerScriptService.ReplicaServer` |

Replica creates its remotes in a `ReplicatedStorage.RemoteEvents` folder; keep the project's own remotes in a differently named folder.
