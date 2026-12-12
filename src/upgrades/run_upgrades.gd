class_name RunUpgrades
extends Node
## The upgrade levels of the running run (story 038). One node in the game scene, found by group like
## PlayerTime (no autoload). Systems read their value through modify() / apply_to() where it is used.
## It never writes to any resource: upgrades never change shared data. A restart reloads the whole scene
## (run_end_screen.gd reload_current_scene), so the levels start empty again and there is no reset method.

## Group every RunUpgrades joins so systems can find it without wiring (see find_for).
const GROUP: StringName = &"run_upgrades"

## Emitted after a pick, with the card and its new level.
signal upgrade_picked(card: UpgradeCardData, level: int)

## Cards the run can offer.
@export var pool: UpgradePool
## Seed of the offer draws; 0 randomizes once in _ready.
@export var draw_seed: int = 0

var _levels: Dictionary[StringName, int] = {}
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _enter_tree() -> void:
	add_to_group(GROUP)


func _ready() -> void:
	if draw_seed == 0:
		_rng.randomize()
	else:
		_rng.seed = draw_seed


## The RunUpgrades of the running scene as seen from from_node, or null when there is none.
static func find_for(from_node: Node) -> RunUpgrades:
	if from_node == null or not from_node.is_inside_tree():
		return null
	return from_node.get_tree().get_first_node_in_group(GROUP) as RunUpgrades


## stat with the scene's upgrades applied (see modify); base unchanged when the scene has no RunUpgrades.
static func apply_to(from_node: Node, stat: StringName, base: float) -> float:
	var run_upgrades: RunUpgrades = find_for(from_node)
	return base if run_upgrades == null else run_upgrades.modify(stat, base)


## Level of the upgrade with this id; 0 when not taken.
func get_level(id: StringName) -> int:
	return _levels.get(id, 0)


## True when the card is at its maximum level.
func is_maxed(card: UpgradeCardData) -> bool:
	return get_level(card.id) >= card.max_level


## Restarts the draw from new_seed, so a probe can repeat an offer.
func set_draw_seed(new_seed: int) -> void:
	draw_seed = new_seed
	_rng.seed = new_seed


## Up to pool.offer_size different cards, drawn by weight from the cards not at max level, without
## repeats. Fewer when fewer remain, empty when none. Advances the seeded generator.
func draw_offer() -> Array[UpgradeCardData]:
	var candidates: Array[UpgradeCardData] = []
	for card: UpgradeCardData in pool.cards:
		if not is_maxed(card):
			candidates.append(card)
	var offer: Array[UpgradeCardData] = []
	while offer.size() < pool.offer_size and not candidates.is_empty():
		var total: float = 0.0
		for card: UpgradeCardData in candidates:
			total += card.weight
		var roll: float = _rng.randf() * total
		var chosen: int = candidates.size() - 1
		for i: int in candidates.size():
			roll -= candidates[i].weight
			if roll < 0.0:
				chosen = i
				break
		offer.append(candidates[chosen])
		candidates.remove_at(chosen)
	return offer


## Raises the card's level by one, never past its maximum, emits upgrade_picked and returns the new level.
func pick(card: UpgradeCardData) -> int:
	var level: int = mini(get_level(card.id) + 1, card.max_level)
	_levels[card.id] = level
	upgrade_picked.emit(card, level)
	return level


## base with every picked upgrade's effects on stat applied at their levels. Order: all ADD terms are
## added to base first (they sum), then all SCALE factors multiply the result.
func modify(stat: StringName, base: float) -> float:
	var result: float = base
	for mode: UpgradeEffect.Mode in [UpgradeEffect.Mode.ADD, UpgradeEffect.Mode.SCALE]:
		for card: UpgradeCardData in pool.cards:
			var level: int = get_level(card.id)
			if level == 0:
				continue
			for effect: UpgradeEffect in card.effects:
				if effect.stat == stat and effect.mode == mode:
					result = effect.apply(result, level)
	return result
