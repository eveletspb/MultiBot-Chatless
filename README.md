<p align="center">
  <img width="1024" height="1024" alt="MultiBot Chatless" src="https://github.com/user-attachments/assets/08aa1768-f5c2-49ce-9fe0-a22adb184ce7" />
</p>

<div align="center">

# MultiBot Chatless

### Bridge-first Playerbots control for World of Warcraft 3.3.5a

<strong>MultiBot Chatless</strong> is a client addon for AzerothCore `mod-playerbots`.
It keeps the familiar MultiBot UI while moving more bot reads and actions away from automatic chat commands and into a structured server bridge.

<br>

<img alt="WoW Version" src="https://img.shields.io/badge/client-WotLK%203.3.5a-lightgrey" />
<img alt="Architecture" src="https://img.shields.io/badge/architecture-bridge--first-success" />
<img alt="Status" src="https://img.shields.io/badge/status-mostly%20chatless-blue" />

</div>

---

## Companion Bridge Required

This repository contains the **client addon**.

For the bridge-first features you also need:

### [`mod-multibot-bridge`](https://github.com/Wishmaster117/mod-multibot-bridge)

Install the addon as:

```text
World of Warcraft/Interface/AddOns/MultiBot
```

The folder must be named `MultiBot`.

---

# What the Addon Does

MultiBot Chatless provides a UI for controlling, inspecting and managing Playerbots without flooding normal gameplay with automatic bot chat replies.

The addon still supports intentional manual Playerbots commands where they are useful, but the main direction is:

```text
UI action
  -> structured addon message
  -> mod-multibot-bridge
  -> validated server-side action/read
  -> structured result
  -> authoritative UI refresh
```

The project is currently **bridge-first / mostly chatless** rather than fully chatless. Remaining automatic chat paths are migrated only after targeted audit and runtime validation.

---

## Audit compatibility update (2026-11-06)

Update the server bridge together with this addon. Exact bag actions now require
`ITEM_IDENTITY_V1` and carry the unique item GUID, including the original item in
a destroy confirmation and both items in a drag/drop. Older bridges do not enable
these actions. Bank responses cannot reopen a closed window. Item actions recover
on timeout/error, and the chat throttle queues only MultiBot's own messages.

Run the regressions from this directory:

```sh
luajit tests/audit_regressions.lua
luajit tests/tank_pull_modes.lua
```

# Main Features

| Area | Current behavior |
| --- | --- |
| **Bot rosters** | My Bots / Altbots, Group, Guild, Friends and Favorites with online/offline presence and structured lifecycle handling. |
| **Bot connect / disconnect** | `ALT_ROSTER_V1`, `BOT_LIFECYCLE_V1` and `BOT_TARGET_RESOLVE_V1` provide structured discovery, target resolution and lifecycle control. Offline EveryBars stay collapsed; online EveryBars expand consistently. |
| **Bot state & strategies** | Framed bot-state reads and structured strategy mutations for migrated controls, including Warlock selectors. |
| **Inventory** | Bag-aware exact inventory for Backpack, Bag 1..4 and Keyring, including empty slots and container filtering. |
| **Item movement** | Whole-stack drag/drop between supported physical inventory slots through the Bridge. |
| **Equipment** | Structured equip and unequip workflows with authoritative refresh. |
| **Trade & item use** | Exact-item Trade, item use and item destruction through dedicated structured actions. |
| **Vendor** | Single-item sale, bulk Sell Vendor, Buyback and Open Items bridge workflows. |
| **Bank / Guild Bank** | Bridge-backed views and actions; exact physical BANK/GBANK deposits are implemented. |
| **Talents** | Premade specialization apply and editable custom talent apply with server verification. |
| **Glyphs** | Glyph display and apply-related workflows integrated with the character UI. |
| **Professions** | Profession recipe browsing/crafting plus targeted item recipes. |
| **Enchanting** | Dedicated Enchanting Trade Service using the native WoW Trade workflow. |
| **Quests** | Bridge-backed quest list and structured bot quest abandon. Native quest sharing remains available. |
| **Loot** | Structured loot profiles and exact persistent always-loot item add/remove. |
| **Group tools** | Formation, Roll, Summon, Stay, Follow, Flee, tank attack, RTI, Pull Control and Disperse use structured bridge commands with aggregate status. |
| **Tank shield** | Right-click to choose the original shield action (standard tank attack) or native Playerbots Pull back, each with its own icon. Selecting a mode saves it per character without starting combat. Left-click executes it. Pull back uses a ranged ability and returns to the tank's starting position after approaching and tagging the target; Stay limits pulls to targets reachable without moving. It requires an updated bridge and never falls back to chat. |
| **Material mail** | A confirmed action in “commands for all bots” sends supported resources from eligible online party/raid bots to the current character and prints one aggregate report. |
| **Character information** | Bot skills, reputations, currencies/emblems, spellbook, stats and PvP stats. |
| **Outfits** | Outfit listing and actions through the Bridge. |
| **SelfBot** | Dedicated enable/disable, strategy and selected action support. |
| **Localization** | Eight runtime locales: `enUS`, `enGB`, `frFR`, `esES`, `deDE`, `ruRU`, `zhCN` and `koKR`. |

---

# Recent Milestone — Alt Roster & Bot Lifecycle

The roster/lifecycle work was merged and post-merge audited on **30 August 2026**.

It standardizes lifecycle behavior across:

- My Bots / Altbots;
- Group;
- Guild;
- Friends;
- Favorites.

User-facing behavior now follows the same rule everywhere:

- **offline bot** → EveryBar collapsed;
- **online bot** → EveryBar expanded;
- roster-specific UI state must not leak into another roster.

The companion Bridge also gained the server-side lifecycle authorization and hardening required for these flows.

---

# Bridge Capabilities

The addon negotiates feature capabilities with the Bridge before using newer paths.

Important current capabilities include:

```text
STATE_FRAMING_V1
STRATEGY_MUTATION_V1
OUTFIT_V1
INVENTORY_V1
INVENTORY_EXACT_V1
ITEM_MOVE_V1
ITEM_EQUIP_V1
ITEM_UNEQUIP_V1
ITEM_TRADE_V1
ITEM_USE_V1
ITEM_SELL_SINGLE_V1
VENDOR_BUYBACK_V1
INVENTORY_BULK_SELL_V1
INVENTORY_OPEN_V1
ITEM_DEPOSIT_EXACT_V1
GROUP_ROLL_V1
GROUP_MATERIAL_MAIL_V1
GROUP_ORDER_V1
ENCHANT_TRADE_V1
CRAFT_RECIPE_TARGET_V1
QUEST_ABANDON_V1
LOOT_RULE_ITEM_V1
TALENT_APPLY_V1
TALENT_SPEC_APPLY_V1
SELF_BOT_V1
SELF_STRATEGY_V1
SELF_ACTION_V1
ALT_ROSTER_V1
BOT_LIFECYCLE_V1
BOT_TARGET_RESOLVE_V1
```

The exact protocol is an implementation detail of the addon and Bridge. The normal user experience should remain UI-driven.

---

# Compatibility & Legacy Chat

The addon deliberately keeps some manual Playerbots commands for diagnostics and explicit gameplay use.

Automatic compatibility fallback is disabled by default:

```lua
MultiBot.allowLegacyChatFallback = false
```

When a migrated Bridge feature is available, the addon should prefer the structured path and wait for authoritative server state instead of pretending an action succeeded locally.

---

# Installation

1. Install and configure AzerothCore with `mod-playerbots`.
2. Install [`mod-multibot-bridge`](https://github.com/Wishmaster117/mod-multibot-bridge) on the server and rebuild AzerothCore.
3. Copy or clone this repository as:

```text
World of Warcraft/Interface/AddOns/MultiBot
```

4. Start the server and log into the WoW 3.3.5a client.
5. Confirm the addon and Bridge handshake successfully.

---

# Usage

Open MultiBot with any of these slash commands:

```text
/multibot
/mbot
/mb
```

You can also open the addon from its minimap button.

When the Bridge is available, supported UI actions automatically use the structured bridge-first path; you do not need to type protocol commands manually.

---

# Current Status

The major read paths and a large part of the action surface are now bridge-first and runtime validated.

The project is **not declared fully chatless yet**. Remaining `SendChatMessage` paths are handled family by family so that useful manual commands are not removed accidentally and legacy compatibility is not broken without testing.

The next normal roadmap item is a targeted audit of collective:

```text
follow
attack
stay
```

No generic arbitrary Playerbots command executor is planned.

Detailed development history, audits, deferred work and technical residuals are tracked in the project documentation.

---

# Documentation

- [`docs/ROADMAP.md`](docs/ROADMAP.md) — technical source of truth, completed milestones, audit references, next work and deferred backlog.
- [`docs/DEBUG_RUNBOOK.md`](docs/DEBUG_RUNBOOK.md) — in-game debug commands, observability guidance and bug-report procedure.

---

# Deferred / Lower-Priority Work

The active roadmap currently keeps these items outside the next normal feature batch:

- exact BANK withdrawal (P3B);
- exact Guild Bank withdrawal (P3C);
- dedicated localized `SOURCE_STALE` UI text;
- moving/re-equipping the equipped bag objects themselves (`BAG_MOVE`);
- `SELL_GREY` follow-up;
- final real Firestone/Spellstone `TEMP_ENCHANTMENT_SLOT` revalidation;
- remaining Warlock LuaLint warnings;
- selected lifecycle/idempotence hardening for older pending-command flows.

---

# Credits

MultiBot Chatless builds on the AzerothCore and `mod-playerbots` ecosystem.

Special thanks to **Macx-Lio** for the original MultiBot Module that this project builds upon.

The project also retains attribution for the external **Jellypowered** bridge work that was audited and selectively adapted during the chatless migration. Details and commit references are preserved in the project roadmap.

---

# Troubleshooting

### The addon does not load

Confirm the folder is named exactly:

```text
MultiBot
```

and is located under:

```text
World of Warcraft/Interface/AddOns/
```

### Bridge features are unavailable

Confirm `mod-multibot-bridge` is installed, configured, compiled and loaded by the same AzerothCore server used by the client.

### I still see some Playerbots chat

That does not automatically mean the Bridge is broken. Manual commands and a small number of intentionally retained or not-yet-migrated paths still exist while the project remains **mostly chatless**.


### Smart inventory cleanup

In **All bots commands**, click the bag icon and confirm. MultiBot sends one
`RUN INVENTORY_CLEANUP~token~SMART_V1` request; the bridge requires
`INVENTORY_CLEANUP_V1`. No chat-command fallback is used.

The bridge processes controlled online bots within 30 yards of the requester.
Each bot must be alive, out of combat, not trading/casting, and able to interact
with a vendor accepting sales. The requester must also be alive and out of combat.

Only bag contents are considered. Equipment, equipped bags, bank contents, keys,
Hearthstones, ammunition, class reagents, unique usable consumables, refundable or
trade-window items, legendary items and protected utility items are kept. Current
quest objectives, source items and quest tools are protected even when the turn-in
count has already been reached. Unrewarded quest starters are also kept.

Playerbots evaluates every remaining item afresh, including its random suffix.
Upgrades, useful consumables, profession materials/tools and other items marked
for use/keeping are preserved. Unneeded items (including auction/disenchant
candidates) are sold; zero-value candidates, including obsolete quest leftovers,
are destroyed through the native item handler. A failed sale is kept and reported,
so a script veto or gold cap cannot turn into accidental destruction.

A batch accepts at most 128 visible bots and shares the existing 10-second heavy
mutation cooldown. Larger selections are rejected before any item is changed.
The chat summary reports sold/destroyed stack counts, failed operations and
skipped bots with reasons. On timeout/disconnection, inspect bags before retrying;
the addon never retries destructive work automatically.

Validation: `luajit tests/inventory_cleanup.lua` and
`luajit tests/audit_regressions.lua` (fake WoW APIs; no live inventory changes).
