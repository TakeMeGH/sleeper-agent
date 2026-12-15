class_name CoopOverlayData
extends Resource
## Texts of the co-op overlay (story 053, online only): the downed player's own state, the out line while spectating,
## the reviver's prompt and the exit counter. The look lives in coop_overlay.tscn. The messages are NetMessagesData's
## (story 054).

@export_group("Down")
@export var down_title: String = "DOWN"
## Under the bleed-out timer while a teammate holds the revive. {name}: the reviver.
@export var reviver_text: String = "{name} is reviving you"

@export_group("Out")
## {name}: the teammate this machine's camera follows.
@export var out_text: String = "OUT — watching {name}"
## The out line when there is nobody to watch (everyone else is down or out too).
@export var out_alone_text: String = "OUT"
@export var out_hint_text: String = "Click: next player"
@export var out_return_text: String = "Back at the next wave"

@export_group("Revive prompt")
## The input action whose first key is shown inside the ring and as {key}.
@export var revive_action: StringName = &"interact"
## {key}: the action's key. {name}: the downed teammate.
@export var revive_prompt_text: String = "Hold {key} to revive {name}"
## While the ring is full and the host has not confirmed the revive yet. {name}: the downed teammate.
@export var revive_waiting_text: String = "Reviving {name}..."

@export_group("Exit")
## {at}: living players inside the exit. {needed}: living players.
@export var exit_count_text: String = "{at}/{needed} at the exit"
