class_name RunEndPlayerRow
extends PanelContainer
## One player on the shared results (story 053, online only): a swatch and the name in the player's colour, kills,
## points and how they went down. This machine's own row uses the RunEndRowLocal look. It shows only what it is
## given; RunEndTeamPanel decides the words.

@onready var _swatch: ColorRect = %Swatch
@onready var _name_label: Label = %NameLabel
@onready var _kills_label: Label = %KillsLabel
@onready var _points_label: Label = %PointsLabel
@onready var _went_down_label: Label = %WentDownLabel


## Shows one player: [param player_name] in [param color], their [param kills] and [param points], [param went_down]
## (already worded), and the own-row look when [param is_local].
func show_player(player_name: String, color: Color, kills: int, points: int, went_down: String,
		is_local: bool) -> void:
	theme_type_variation = &"RunEndRowLocal" if is_local else &"RunEndRow"
	_swatch.color = color
	_name_label.text = player_name
	_name_label.add_theme_color_override(&"font_color", color)
	_kills_label.text = str(kills)
	_points_label.text = str(points)
	_went_down_label.text = went_down
