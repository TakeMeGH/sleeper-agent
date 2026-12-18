class_name PauseMenuData
extends Resource
## Texts, input and behaviour of the solo pause menu.

@export_group("Text")
@export var title: String = "PAUSED"
@export var resume_text: String = "Resume"
@export var restart_text: String = "Restart"
@export var menu_text: String = "Main menu"
## Hidden on the web build, where a page cannot quit.
@export var quit_text: String = "Quit to desktop"
## The run so far, bottom right. Placeholders {wave} {time} {kills}.
@export var run_line: String = "Wave {wave}  ·  {time}  ·  {kills} kills"

@export_group("Input")
## Opens and closes the menu (key repeats ignored).
@export var toggle_action: StringName = &"ui_cancel"

@export_group("Behaviour")
## Pause when the game window loses focus (alt-tab, another browser tab).
@export var pause_on_focus_loss: bool = true
## Web build: pause when the browser releases the captured mouse. The browser takes Esc to release it, so the key
## itself may never reach the game there.
@export var pause_on_mouse_release_web: bool = true

@export_group("Layout")
## Above the HUD, the fade and the death tip; below the results (30) and the loading screen.
@export var layer: int = 28
