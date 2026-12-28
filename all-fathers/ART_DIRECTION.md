# Bapak Simulator — Art Direction

This document sets the permanent visual and camera direction for Bapak Simulator.
It applies to every future environment, character, furniture, and interaction.
If a new piece of work conflicts with this document, this document wins, unless
the document itself is updated first.

---

## 1. Art style

**Target: semi-realistic 3D with a warm, cozy Indonesian home atmosphere.**

| Do | Avoid |
|---|---|
| Believable shapes with real thickness, bevels and detail | Blocky low-poly primitives as final art |
| Real-world proportions for people, furniture and buildings | Exaggerated cartoon proportions (big heads, chunky limbs) |
| Realistic materials: wood grain, ceramic, fabric, metal, plaster | Flat single-colour surfaces as final art |
| Natural sunlight, soft shadows, warm interior light | Harsh, saturated or neon lighting |
| Slightly lived-in: small clutter, wear, everyday objects | Sterile, perfectly clean showroom spaces |

### 1.1 Indonesian authenticity
Environments should feel like a real Indonesian family home (for example a
*perumahan* house). Typical elements to draw on:

- **Architecture:** a front *teras*, a *pagar* (fence/gate), ceramic floor tiles
  (40×40 or 60×60 cm), painted plaster walls, *roster* ventilation blocks,
  wooden or aluminium window frames with *teralis* (window grilles), a gypsum
  ceiling (*plafon*), a clay or metal roof (*genteng*).
- **Furniture and objects:** wooden or fabric sofa set, TV cabinet, *toples kue*
  (snack jars), dining table with a *tudung saji* (food cover), *galon* water
  dispenser, two-burner gas stove with an LPG *tabung*, rice cooker, shoe rack
  at the entrance, wall clock, framed family photos, calendars.
- **Bathroom (future):** *bak mandi*, *gayung*, ceramic wall tiles.

### 1.2 Proportions and scale
1 Godot unit = 1 metre. Use real measurements as the default:

| Item | Typical size |
|---|---|
| Adult man (Bapak) | ~1.65–1.75 m tall |
| Ceiling height | 2.8–3.2 m |
| Interior door | 0.8–0.9 m wide, 2.1 m tall |
| Front door | 0.9–1.0 m wide (single), 2.1–2.2 m tall |
| Kitchen counter | 0.85–0.9 m tall, 0.6 m deep |
| Dining table | 0.75 m tall |
| Chair / sofa seat | 0.42–0.45 m high |
| Coffee table | 0.4–0.45 m tall |

Walkways must stay at least **0.8 m** wide so the player can move comfortably.

### 1.3 Materials and lighting
- Use physically based materials (albedo, normal, roughness; metallic only for
  metals). Textures are stored in `assets/textures/`.
- Lighting should read as **tropical daylight**: a warm sun, soft ambient light,
  and visible but soft shadows. Interiors are warm and inviting.
- Night or evening scenes (future) use warm indoor lamps against a cool exterior.

---

## 2. Camera system

### 2.1 Primary camera: isometric 3D
- The default way to play and explore.
- Fixed isometric angle that follows the father smoothly.
- Environments are built for this view: walls nearest the camera are low
  ("cut away") or hidden, so the player and the room interior stay visible.

### 2.2 Secondary camera: first person
- Used **only** for selected immersive interactions, for example sitting on the
  sofa watching TV, eating at the dining table, cooking at the stove, or
  reading at the terrace.
- **Optional and context-dependent:** an interaction may offer first person,
  but the game must never force the player into it for normal movement.

### 2.3 Switching rules
- Transitions between cameras are **smooth** (blended position, rotation and
  field of view over a short time), never an instant cut.
- The player's position does **not** change because of a camera switch. The
  father stays where he is; only the camera moves (to his head height for
  first person, back to the isometric position on exit).
- Leaving first person always returns to the isometric camera in its normal
  follow position.

---

## 3. Current state and transition

The current prototype (0.1 and 0.2) uses **simple box-and-cylinder placeholder
geometry**. This was intentional for fast prototyping and is **not** the final
art style.

Rules for moving toward the target style:

1. **Keep what works.** The current father controller, isometric camera, room
   layout, collision and scale are kept. Do not redesign the character controller
   or camera until a task explicitly asks for it.
2. **Replace art piece by piece.** A placeholder is swapped for a semi-realistic
   version while its collision, size and position stay the same. Gameplay is
   unaffected.
3. **Placeholder rule:** new placeholder geometry is acceptable during
   prototyping, but it must use correct real-world proportions so the final
   models can drop in without changing layouts.

---

## 4. Asset conventions

- **Models:** glTF 2.0 (`.glb`) in `assets/models/`, typically made in Blender.
  Scale in metres, Y up.
- **Facing:** furniture and props face **+Z**, with their origin at the centre of
  their footprint on the floor (y = 0). This matches the existing furniture scenes
  in `scenes/environment/furniture/`.
- **Scenes:** each reusable object is its own scene (a `StaticBody3D` root with the
  model and a simple collision shape). Collision shapes stay simple (boxes or
  capsules), even when the visual model is detailed.
- **Materials:** reusable materials live in `assets/materials/`; textures live in
  `assets/textures/`.
- **Licensing:** only use assets that the project owns or whose licence allows use
  in a commercial game, and record the source and licence of every external asset.

---

## 5. Technical notes for the art direction

- The project currently uses the **Compatibility** renderer, which runs on most
  hardware. Semi-realistic lighting (global illumination, better shadows,
  screen-space effects) looks noticeably better on the **Forward+** renderer.
  Switching renderers is a separate, deliberate decision. Do not change it as a
  side effect of other work.
- Detailed models must stay light enough for smooth play: use LODs and keep
  texture sizes reasonable (1K–2K for furniture).
