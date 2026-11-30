class_name WeaponBoxData
extends BuyStationData
## The weapon box (story 027): price (inherited), roll and offer times, the pool with weights and rarity
## classes, and the look of the roll. Every value of the box lives here.

@export_group("Pool")
@export var pool: Array[WeaponBoxEntry] = []

@export_group("Timing")
## Seconds the models cycle (world time).
@export var roll_seconds: float = 4.0
## Seconds the landed gun can be taken (world time).
@export var offer_seconds: float = 8.0
## Seconds the lid takes to shut after an untaken offer or a take.
@export var close_seconds: float = 0.4
## Seconds the gun shows blinking at the end of the offer.
@export var blink_seconds: float = 2.0
@export var blink_hz: float = 6.0
## Degrees the lid opens while the box is in use.
@export var lid_open_degrees: float = 70.0

@export_group("Cycle")
## Seconds between model swaps at the start and at the end of the roll (eased between).
@export var cycle_interval_start: float = 0.08
@export var cycle_interval_end: float = 0.5
@export var cycle_ease_power: float = 2.5

@export_group("Landed gun")
@export var float_height: float = 1.1
@export var sunk_height: float = 0.3
@export var turn_degrees_per_second: float = 60.0
## Seconds the model takes to rise from the box to float_height as the lid opens.
@export var rise_seconds: float = 0.6
## Seconds the taken gun flies toward the player (fraction of the way set by fly_fraction).
@export var fly_seconds: float = 0.25
@export_range(0.0, 1.0, 0.05) var fly_fraction: float = 0.8

@export_group("Light")
## Glow colour per rarity class (index = WeaponBoxEntry.rarity).
@export var rarity_glow_colors: Array[Color] = [Color(0.8, 0.9, 1.0)]
## Volume of the landing sting per rarity class.
@export var rarity_sting_volumes: Array[float] = [0.7]
@export var idle_light_color: Color = Color(1.0, 0.85, 0.5)
@export var idle_light_energy: float = 0.8
@export var roll_light_energy: float = 3.0
@export var landed_light_energy: float = 4.0
## Burst of light as the lid flips open on a buy: peak energy, fading to roll_light_energy over flash_seconds.
@export var flash_energy: float = 12.0
@export var flash_seconds: float = 0.35

@export_group("Box sounds")
@export var idle_loop: AudioStream
@export var idle_loop_volume: float = 0.2
@export var tick_clip: AudioStream
@export var tick_volume: float = 0.5
## Roll jingle, played once when the roll starts.
@export var jingle_clip: AudioStream
@export var jingle_volume: float = 0.5
## Landing sting per rarity class (volume from rarity_sting_volumes).
@export var rarity_sting_clips: Array[AudioStream] = []
@export var close_clip: AudioStream
@export var close_volume: float = 0.9

@export_group("Prompt")
## Refusal wording when the player carries every gun in the pool (the busy wording is refuse_unavailable_text).
@export var refuse_empty_text: String = "NOTHING LEFT TO ROLL"
## Prompt name line during the offer; {gun} is the landed gun. No price is shown then.
@export var offer_prompt_format: String = "TAKE {gun}"
@export var offer_description: String = "Hold to take the gun"
