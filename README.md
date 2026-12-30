<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset=".github/assets/logo-white.png">
  <img src=".github/assets/logo-black.png" alt="Marauth logo" width="120">
</picture>

# Marauth

**An open source roleplay framework for Garry's Mod.**<br>The foundation of Project: Resilience, our Half-Life 2 roleplay server.

[![Wiki build](https://github.com/Project-Marauth/framework/actions/workflows/build-wiki.yml/badge.svg?branch=master)](https://github.com/Project-Marauth/framework/actions/workflows/build-wiki.yml) [![Licence: MIT](https://img.shields.io/badge/licence-MIT-blue)](LICENSE)

[Documentation](https://wiki.project-marauth.com) · [Getting started](manuals/01-getting-started.md) · [Skeleton schema](https://github.com/Project-Marauth/skeleton) · [Get help](.github/SUPPORT.md)

</div>

Marauth gives you the systems a roleplay server needs and leaves the setting, content and rules to you. Your game is a **schema**: a separate gamemode that derives from Marauth, so you can update the framework without touching your own work.

> [!WARNING]
> Marauth has not reached version 1.0. Its APIs can change between versions, and it comes without a support guarantee or warranty.

## What you get

- **Characters:** several characters per player, with a creation screen and saved data for each one.
- **Grid inventory:** stacking, equipment and apparel slots, item durability and storage containers.
- **Roleplay systems:** factions, classes, chat, commands, currency, crafting, progression, needs, voice and quizzes.
- **World building:** Build Mode, zones and an in-game World Editor.
- **Staff tools:** permissions with inheritance and immunity, moderation records, live logs, support tickets and observer mode.
- **Interface toolkit:** shared fonts, colours, panels and menus, plus HUD layers drawn through shaders.
- **Languages:** text follows each player's game language, with 11 languages included.
- **Storage:** SQLite with no setup, or MySQL through configuration.

[Framework Systems](manuals/08-framework-systems.md) gives the full tour.

## Quick start

**1. Install the framework and the skeleton schema** in `garrysmod/gamemodes/`:

```sh
git clone https://github.com/Project-Marauth/framework.git marauth
git clone https://github.com/Project-Marauth/skeleton.git marauth-skeleton
```

The framework folder must be called `marauth`. If you download a ZIP instead, rename the extracted folder.

**2. Start your server with the schema**, not with `marauth` itself:

```text
+gamemode marauth-skeleton +map gm_construct
```

**3. Build your own game.** [Creating a Schema](manuals/02-creating-a-schema.md) turns the skeleton into your own schema.

No binary modules or other gamemodes are required. [Getting Started](manuals/01-getting-started.md) covers the Workshop content for players and the optional modules.

## Documentation

| I want to | Read |
| --- | --- |
| Learn the framework step by step | [Manuals](manuals/README.md) |
| Add factions, items, commands or recipes | [Creating Content](manuals/creating-content/README.md) |
| Package a feature as an addon | [Addons and File Loading](manuals/03-addons-and-file-loading.md) |
| Move from Clockwork, NutScript, Helix, Parallax, impulse or DarkRP | [Backporting](manuals/backporting/README.md) |
| Look up a function or hook | [API reference](https://wiki.project-marauth.com/libraries/) and [hooks](https://wiki.project-marauth.com/hooks/) |

## Contributing

Bug reports, ideas and pull requests are welcome. Read [CONTRIBUTING.md](CONTRIBUTING.md) and the [Code of Conduct](CODE_OF_CONDUCT.md) first.

Found an exploit? Do not open a public issue. Follow the [security policy](SECURITY.md) instead.

<details>
<summary><b>Working on the documentation wiki</b></summary>

<br>

The manuals and the generated API reference are published to <https://wiki.project-marauth.com>.

1. `tools/generate_docs.py` scans `gamemode/src` and `gamemode/addons` for GLuaLS `---@` doc comments. It writes Markdown into `docs/` (gitignored) and regenerates `mkdocs.yml`. The hand-written guides in `manuals/` and `home.md` are copied in.
2. `mkdocs build` renders `docs/` into `site/` (gitignored).
3. The `project-marauth-wiki` Cloudflare Worker serves `site/` and owns the custom domain. See `wrangler.jsonc`.

`.github/workflows/build-wiki.yml` runs all three on every push to `master` that touches `gamemode/**`, `manuals/**`, `home.md` or the documentation tooling, and when started by hand.

**Build it locally**

```sh
pip install -r tools/requirements.txt
python tools/generate_docs.py
python -m mkdocs serve          # live preview on http://127.0.0.1:8000
python -m mkdocs build --strict # or render into ./site (CI uses --strict)
```

A Markdown link in a doc comment that points at a `.lua` file is rewritten to the generated page for that source. If that page does not exist, the link becomes plain text. Any other broken link fails the build, because CI uses `--strict`.

**Deploy secrets**

The workflow needs two repository secrets on `Project-Marauth/framework`:

- `CLOUDFLARE_API_TOKEN`: a token with **Workers Scripts: Edit** and **Zone: DNS: Edit**. The DNS scope lets the first deploy create the `wiki` record for the custom domain.
- `CLOUDFLARE_ACCOUNT_ID`: the account ID from the Cloudflare dashboard URL.

</details>

## Licence and credits

Copyright (c) 2026 Riggs, bloodycop and the Marauth contributors.

Marauth is released under the [MIT License](LICENSE). You may use, change, share and sell it, also as part of closed-source work, as long as you keep the copyright and licence notice. It comes without any warranty.

Marauth is its own framework, built in-house. It follows the same practices as Parallax, our earlier framework, and includes some code from Parallax and other credited open-source projects.

**Some bundled material belongs to others and keeps its own terms instead of the MIT License.**

<details>
<summary><b>Third-party material and its terms</b></summary>

<br>

- Code from Helix, NutScript, the Parallax Framework and Mantle is listed with its licences in the [third-party notices](THIRD_PARTY_NOTICES.md).
- The third-party libraries in `gamemode/src/external` belong to their authors, as credited in the files. `cl_outline.lua` (WardenPotato and ShadowBonnieRUS) and `cl_scrcache.lua` (Srlion and Winkarst) were published without a licence.
- The `base_*`, `edit_*` and `gmod_*` entities in `entities/entities`, and the tools, weapons and menu code in `gamemode/addons/spawnmenu` that are ported from Sandbox, come from Garry's Mod and belong to Facepunch Studios.
- `gamemode/addons/spawnmenu/shared/rubat_extended_spawnmenu.lua` is the Extended Spawnmenu addon by Robotboy655.
- The instructor lessons, textures and map definitions are Valve's; see the [attribution](gamemode/addons/tutorials/INSTRUCTOR.md#attribution).
- The [nameplate](content/materials/marauth/icons/nameplates/LICENSE.txt) and [requirement](content/materials/marauth/icons/requirements/LICENSE.txt) icons list their sources and licences beside the files.
- The fonts in `content/resource/fonts` and `tools/wiki/assets/fonts` belong to their publishers.
- `tools/shaders/bin/ShaderCompile.exe` is a third-party tool by SCell555; see the [shader notes](tools/shaders/README.md).

</details>
