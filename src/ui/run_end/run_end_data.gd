class_name RunEndData
extends Resource
## Texts and timing of the run-end screen. Its layout and look are in run_end_screen.tscn and menu_theme.tres.

@export_group("Text")
@export var title: String = "YOUR BODY GAVE OUT"
@export var time_label: String = "TIME"
@export var wave_label: String = "WAVE"
@export var kills_label: String = "KILLS"
## Points earned this run (story 024).
@export var points_label: String = "POINTS"
@export var best_label: String = "Session best"
## Placeholders {time} {wave} {kills}.
@export var best_line: String = "{time}  ·  wave {wave}  ·  {kills} kills"
@export var new_best_text: String = "NEW BEST"
@export var restart_button: String = "Play again"
## Solo: back to the title screen.
@export var menu_button: String = "Main menu"
@export var reason_passed_out: String = "YOU PASSED OUT"
@export var reason_heart_attack: String = "HEART ATTACK"

@export_group("Online")
## Story 053: the title of the shared results (replaces title; the reason line, kills, points, best and the solo
## choices hide).
@export var online_title: String = "EVERYONE IS DOWN"
@export var team_player_caption: String = "PLAYER"
@export var team_kills_caption: String = "KILLS"
@export var team_points_caption: String = "POINTS"
@export var team_went_down_caption: String = "WENT DOWN"
@export var went_down_passed_out: String = "Passed out"
@export var went_down_heart_attack: String = "Heart attack"
## Shown instead of the heart's reason when the player bled out.
@export var went_down_bled_out: String = "Bled out"
@export var restart_choice_text: String = "Restart"
@export var menu_choice_text: String = "Main menu"
@export var waiting_for_host_text: String = "Waiting for the host"
@export var leave_choice_text: String = "Leave"

@export_group("Timing")
## Real seconds to wait after the run ends before the screen appears (story 018 hook; 0 = at once).
@export var show_delay_seconds: float = 0.0
## Real seconds after the screen appears during which the choices and the restart input are ignored.
@export var restart_input_guard: float = 0.75

@export_group("Layout")
## Canvas layer of the screen.
@export var layer: int = 30
