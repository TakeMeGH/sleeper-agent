class_name UpgradeOfferData
extends Resource
## Timing, look and sound slots of the upgrade offer (story 038). Layout lives in upgrade_offer.tscn and
## upgrade_card.tscn; this resource holds every value the scripts read.

@export_group("Timing")
## Real seconds between the wave being cleared and the cards appearing (the world still runs).
@export var beat_seconds: float = 0.8
## Real seconds between one card dealing in and the next.
@export var deal_gap_seconds: float = 0.12
## Real seconds after the last card is dealt in before a click or key can pick, so a shot or weapon key
## pressed as the wave ended does not pick a card by accident.
@export var pick_guard_seconds: float = 0.35
## Real seconds from the pick to the tree resuming: the pulse and the fall-away play inside it, and the dim fades out
## over its last dim_fade_out_seconds (0 = clear at once).
@export var pick_hold_seconds: float = 0.55
## Physics frames the game runs with the mouse still free after the pick, so the click that picked a card is
## dropped by the weapon holder and never fires a shot.
@export var resume_physics_frames: int = 2

@export_group("Dim")
## Colour of the dim over the paused world (alpha ignored; dim_opacity sets it).
@export var dim_color: Color = Color(0.0, 0.0, 0.0, 1.0)
## Opacity of the dim, 0-1.
@export_range(0.0, 1.0, 0.01) var dim_opacity: float = 0.65
## Real seconds the dim (and the header) fades in after the beat.
@export var dim_fade_in_seconds: float = 0.25
## Real seconds the dim fades out at the end of the pick.
@export var dim_fade_out_seconds: float = 0.2

@export_group("Deal")
## Pixels below its place a card starts when dealt in.
@export var deal_from_below_pixels: float = 90.0
## Scale a card starts at when dealt in (1 = full size).
@export var deal_start_scale: float = 0.85
## Real seconds a card takes to settle (ease out).
@export var deal_seconds: float = 0.32

@export_group("Hover")
## Pixels a hovered card lifts.
@export var hover_lift_pixels: float = 14.0
## Scale of a hovered card.
@export var hover_scale: float = 1.06
## Modulate of a hovered card (values above 1 brighten).
@export var hover_modulate: Color = Color(1.25, 1.2, 1.1, 1.0)
## Real seconds the hover lift takes, in and out.
@export var hover_seconds: float = 0.12

@export_group("Pick")
## Scale the picked card pulses to.
@export var pick_pulse_scale: float = 1.14
## Modulate the picked card flashes to.
@export var pick_flash_color: Color = Color(1.6, 1.45, 1.1, 1.0)
## Real seconds of the whole pulse (up and back).
@export var pick_pulse_seconds: float = 0.24
## Pixels the other cards fall.
@export var dismiss_fall_pixels: float = 160.0
## Degrees the other cards tilt as they fall (the left one tilts one way, the right one the other).
@export var dismiss_tilt_degrees: float = 6.0
## Real seconds the other cards take to fall and fade.
@export var dismiss_seconds: float = 0.3

@export_group("Text")
## Line above the cards.
@export var header_text: String = "CHOOSE ONE"

@export_group("Online")
## Story 052 part C: the Waiting line when one other player is still choosing (online only; solo never shows it).
## {names} is their name (as RemotePlayer shows it), {count} 1, {seconds} the whole seconds left on the timer.
@export var waiting_one_text: String = "Waiting for 1 player: {names} ({seconds} s)"
## The Waiting line when several are: {count} how many, {names} joined by waiting_name_separator, {seconds} as above.
@export var waiting_many_text: String = "Waiting for {count} players: {names} ({seconds} s)"
## Between two names in the Waiting line.
@export var waiting_name_separator: String = ", "

@export_group("Input")
## Physical keycodes that pick the card at the same index (left to right): the 1, 2 and 3 keys.
@export var pick_keycodes: PackedInt32Array = PackedInt32Array([KEY_1, KEY_2, KEY_3])

@export_group("Level pips")
## A pip for a level the player already has.
@export var pip_owned_color: Color = Color(0.78, 0.78, 0.75, 1.0)
## The pip this pick adds.
@export var pip_new_color: Color = Color(1.0, 0.84, 0.4, 1.0)
## A level not reached yet.
@export var pip_empty_color: Color = Color(0.22, 0.22, 0.24, 1.0)

@export_group("Sounds")
## Audio bus the offer's sounds play on.
@export var sound_bus: StringName = &"SFX"
@export var deal_volume_db: float = -8.0
@export var hover_volume_db: float = -14.0
@export var pick_volume_db: float = -6.0
## Sting as each card deals in.
@export var deal_sound: AudioStream
## Hover on a card.
@export var hover_sound: AudioStream
## Confirming sound on a pick.
@export var pick_sound: AudioStream
