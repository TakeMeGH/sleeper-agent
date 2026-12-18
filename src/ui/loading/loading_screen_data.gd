class_name LoadingScreenData
extends Resource
## Texts and timing of the loading screen that covers the change from the title screen to the run.

@export_group("Text")
## Small red heading above the tip.
@export var tip_heading: String = "TIP"
## The word at the bottom right while the run loads.
@export var loading_text: String = "LOADING"
## Tips to pick one from at random; none (or no list): the tip block hides.
@export var tips: TipListData

@export_group("Loading")
## Load on a worker thread so the screen keeps animating while it loads. Off: in testing on 2026-12-19 one start in
## about twenty never finished its threaded load, so by default the load blocks the main thread once the screen has
## been drawn (the web build has one thread and always loads that way; the game loaded that way before too).
@export var background_load: bool = false

@export_group("Timing")
## Real seconds the screen stays up at least, counted from load_scene(), so a fast load never just flashes it.
@export var min_seconds: float = 1.0
## Frames to wait after load_scene() before the load starts, so the screen is drawn first. The web build has one
## thread and the load blocks it: without this the player would see the title screen frozen, not this screen.
@export var draw_frames_before_load: int = 2
## Frames the new scene runs under the screen before it fades out (its first frames compile shaders and the level
## settles its navigation).
@export var settle_frames: int = 6

@export_group("Layout")
## Canvas layer, above everything the game scene draws.
@export var layer: int = 100
