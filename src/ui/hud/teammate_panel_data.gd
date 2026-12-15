class_name TeammatePanelData
extends Resource
## Behaviour, texts and state colours of the status bar's teammate row (story 054, online only). The layout and base
## look live in src/ui/hud/teammate_panel.tscn, teammate_item.tscn and assets/data/ui/hud_theme.tres (TeamName,
## TeamCaption, TeamState); the zone colours of the heart rate are HudData.zone_colors, shared with the own heart box.

@export_group("Timing and limits")
## Redraws per real second (the bleed-out timer counts down between the signals that also redraw an item).
@export_range(1.0, 60.0, 0.5) var refresh_hz: float = 10.0
## A teammate whose newest state is older than this (real seconds) has their heart rate dimmed.
@export_range(0.1, 30.0, 0.1) var stale_seconds: float = 2.0
## Most teammates shown (sessions hold 4 players: 3 teammates fit the row at 1280 px).
@export_range(1, 8) var max_items: int = 3

@export_group("Text")
## A downed teammate's line. {time}: the bleed-out timer, m:ss rounded up (as their name tag shows it).
@export var down_format: String = "DOWN {time}"
## A teammate who bled out (spectating until the next wave returns them).
@export var out_text: String = "OUT until next wave"
## Shown before a teammate's first state has arrived.
@export var no_state_text: String = "-"

@export_group("State colours")
## DOWN line.
@export var down_color: Color = Color(1.0, 0.25, 0.22)
## OUT line.
@export var out_color: Color = Color(0.4, 0.4, 0.42)
## The "-" before a first state.
@export var no_state_color: Color = Color(0.4, 0.4, 0.42)
## The DOWN line while a revive is held on them (their bleed-out timer is paused).
@export var paused_modulate: Color = Color(1.0, 1.0, 1.0, 0.45)
## The heart rate while their state is stale (see stale_seconds).
@export var stale_modulate: Color = Color(1.0, 1.0, 1.0, 0.45)

@export_group("Danger")
## Heart zones in which the item's heart pulses (the item's Pulse "danger" animation). It also pulses whenever a
## danger countdown runs (the teammate state's danger_reason is set).
@export var danger_zones: Array[HeartRate.Zone] = [HeartRate.Zone.LOW, HeartRate.Zone.HIGH]
