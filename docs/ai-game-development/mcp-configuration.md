# MCP configuration

## Selection

**Selected:** `OREBRON/godot-mcp` (`https://github.com/OREBRON/godot-mcp`).

It is a current Godot 4 integration tested with Godot 4.7.2, distributed as a static Windows binary, and provides project inspection, real-Godot script checks, tests, export, game launch/output/stop, runtime input, screenshots, scene-tree inspection, and undoable editor scene/node operations. It binds its bridge to localhost and documents the security boundary.

**Alternative reviewed:** `Godot4-Addons/godot-agent-kit` (`https://github.com/Godot4-Addons/godot-agent-kit`). It has a broader QA/editor/asset feature set and MIT license, but the repository currently reports one commit, its Windows support is explicitly untested, and optional provider/download integrations expand the review surface. It was not installed.

## Official OREBRON setup

The repository documents this exact sequence:

```text
godot-mcp config --project F:\My Own Games\cube away
```

That command prints the client-specific `.mcp.json` block and a `claude mcp add` command using absolute paths. The server is not registered here because no Godot executable or `godot-mcp` binary is available, and inventing a client block would violate the upstream instructions.

After installing the Windows release binary and copying `addons/godot_mcp/` into this project, enable the plugin in Godot and use the generated block. Prefer the `project` and `game` tool groups initially; add `scene`, `node`, and `settings` only when editor manipulation is needed.

## Status

**PARTIALLY COMPLETED:** repository comparison and safe selection are complete. Server download, plugin installation, generated client registration, startup, tool discovery, and connection verification are blocked by the missing Godot executable and unavailable server binary. No existing MCP configuration was modified.

## Phase 2 verification addendum — 2026-12-12

OREBRON's official README was fetched and confirms the required sequence: obtain the OS/CPU binary, copy `addons/godot_mcp/`, enable the plugin, then run `godot-mcp config --project <absolute-path>`. The official GitHub Releases page currently reports no releases, and the README's alternative `go install github.com/orebron/godot-mcp/cmd/godot-mcp@latest` route cannot be used because `go` is not installed. The project addon was not copied from an unverified source, `godot-mcp config` was not run, and no client registration was invented. `mcp server.list` showed no supported local MCP registration/configuration server for adding this binary. Status remains **BLOCKED** for installation, startup, tool discovery, and connection verification.

## Phase 3 outcome — 2026-12-13

The official OREBRON source was built successfully with official Go 1.27.4 because its `go.mod` requires Go 1.27.3 and the Releases page has no binary assets. The binary is `tools/godot-mcp.exe`; the official addon is installed at `addons/godot_mcp/`; and `project.godot` enables the plugin.

A project-scoped Codex configuration is now present at `.codex/config.toml` using the official `[mcp_servers.godot]` stdio schema, absolute command path, project path, explicit Godot path, and bounded timeouts. The protected user-level Codex file was not modified.

Verification succeeded through the official Go MCP SDK `CommandTransport`: a real `project_info` call returned Exit Vector metadata, Godot 4.7.2, and `editor.connected=true` with the visible editor. The headless editor also logged `Godot MCP: listening on 127.0.0.1:6510`; bridge creation is editor-mode dependent.
