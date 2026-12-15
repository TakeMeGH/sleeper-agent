class_name UpgradePool
extends Resource
## The cards a run can offer (story 038).

## Every upgrade of the pool.
@export var cards: Array[UpgradeCardData] = []
## How many different cards one offer shows at most.
@export var offer_size: int = 3
