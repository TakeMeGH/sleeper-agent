class_name CoopMenuData
extends Resource
## Texts and input of the Esc menu online (story 054, CoopMenu). The look lives in coop_menu.tscn and menu_theme.tres.

@export_group("Texts")
## The panel's heading.
@export var title_text: String = "MENU"
## Under the heading: nothing stops while the menu is open.
@export var running_note_text: String = "The game keeps running."
## Above the buttons on the host (its leaving ends the session for everyone, D3).
@export var host_note_text: String = "Leaving ends the run for everyone."
## Above the buttons on a client (joins happen only in the lobby, D2).
@export var client_note_text: String = "You cannot rejoin this run."
@export var resume_text: String = "Resume"
@export var leave_text: String = "Leave run"
## On the Leave button once it is chosen, until the session has ended.
@export var leaving_text: String = "Leaving..."

@export_group("Input")
## The action that opens and closes the menu. Key repeats never toggle it.
@export var toggle_action: StringName = &"ui_cancel"
## Actions other systems poll from Input and that the player hold does not cover: released when the menu opens and on
## each of their presses while it is open. Shift, the two consume holds, and fire (SpectateCamera's switch).
@export var blocked_actions: Array[StringName] = [&"shift_ability", &"dose_cigarette", &"dose_coffee", &"fire"]
