# itch.io page

Everything to paste into the project form at <https://itch.io/game/new>. Build the downloads first with `./package-itch.sh`.

## Settings

| Field | Value |
| --- | --- |
| Title | Ashen Gate |
| Short description | A first-person dark fantasy about the bell-wright who built the city's locks, and what they were for. |
| Classification | Games |
| Kind of project | Downloadable |
| Release status | In development |
| Pricing | No payments |
| Uploads | `dist/itch/ashen-gate-windows.zip` marked Windows, `dist/itch/ashen-gate-linux.zip` marked Linux |
| Genre | Action |
| Tags | first-person, dark-fantasy, singleplayer, story-rich, 3d, godot, atmospheric |
| AI generation disclosure | Answer this yourself. Code was written with AI help. Say yes for graphics, sound or text if any of those were too. |
| Community | Comments on |
| Visibility | Restricted, with a password or download keys, until the first few people have finished Chapter I |

## Description

The bells are tolling again, and people are disappearing.

You are Caelen, the bell-wright who helped build the city's locks. Seven years after your exile you come home to a drowned court, a sealed gate and an archivist who knows what the locks were for.

- **Eighteen chapters** in three acts, from the Sunken Court to the Isle of Two Blades
- **Four weapons and a pair of hands:** freeze water to walk on it, pull a shield off its owner, catch a spell and throw it back
- **Decisions that stay with you.** What you keep, burn or give back changes who speaks to you later
- **Levels that loop back on themselves,** with shortcuts to open and side routes to find

**This is a playtest build.** Expect rough edges. I'd love to hear where you stopped, where you got lost and which fight felt unfair.

You need a 64-bit PC with a Vulkan graphics card, a mouse and a keyboard. Gamepads barely work yet, and keys can't be rebound.

Bonaval is based on a 3D reconstruction of Santa María de Bonaval by javierb507. Made with Godot Engine.

## Pictures

`packaging/page` holds a 630×500 cover and five screenshots: the Sunken Court, the Glass Parish, the Black Expedition, the Crown of Briars and the Isle of Two Blades. The packager copies them to `dist/itch/page`.

## Questions for testers

1. Where did you stop playing, and why?
2. Where were you lost or stuck for more than a couple of minutes?
3. Which fight was unfair? Which was too easy?
4. What do you think the story is about so far?
5. What graphics card do you have, and did it run smoothly?

## Uploading with butler

Later uploads are quicker with [butler](https://itch.io/docs/butler/), and players who use the itch app then only download what changed.

```bash
butler login
butler push dist/itch/ashen-gate-windows.zip YOUR-NAME/ashen-gate:windows --userversion-file dist/itch/version.txt
butler push dist/itch/ashen-gate-linux.zip YOUR-NAME/ashen-gate:linux --userversion-file dist/itch/version.txt
```
