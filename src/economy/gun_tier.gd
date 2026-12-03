class_name GunTier
extends Resource
## One gun tier of the slot machine (story 030): its name, colour and landing sting. The tier a gun belongs to is
## WeaponBoxEntry.tier; WeaponBoxData.tiers lists these in tier order (index 0 = T1 Common).

## Player-facing name, for example "Epic".
@export var display_name: String = ""
## Glow and label colour of the tier (the machine's light, the won gun's name, the HUD slot).
@export var color: Color = Color.WHITE
## Linear volume of the landing sting.
@export_range(0.0, 1.0, 0.01) var sting_volume: float = 0.7
## Sting played when a gun of this tier lands (null = silent).
@export var sting_clip: AudioStream
