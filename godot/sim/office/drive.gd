extends RefCounted

# Supply in sanitary, water, food and comfort points, respectively.
const SUPPLY: Dictionary[String, Vector4i] = {
	"toilet": Vector4i(14, 0, 0, 0),
	"water_dispenser": Vector4i(0, 9, 0, 0),
	"kitchen_sink": Vector4i(0, 2, 0, 0),
	"sink": Vector4i(0, 2, 0, 0),
	"coffee_machine": Vector4i(0, 0, 5, 0),
	"fridge": Vector4i(0, 0, 30, 0),
	"gumball_machine": Vector4i(0, 0, 5, 1),
	"microwave": Vector4i(0, 0, 5, 0),
	"stove": Vector4i(0, 0, 10, 0),
	"snack_vending_machine": Vector4i(0, 0, 10, 1),
	"ac_unit": Vector4i(0, 0, 0, 3),
	"barbell_bench": Vector4i(0, 0, 0, 1),
	"beanbag": Vector4i(0, 0, 0, 2),
	"plant_flower": Vector4i(0, 0, 0, 1),
	"sofa": Vector4i(0, 0, 0, 6),
	"squat_rack": Vector4i(0, 0, 0, 1),
	"table_football": Vector4i(0, 0, 0, 5),
	"table_tennis": Vector4i(0, 0, 0, 9),
	"tv_and_consoles": Vector4i(0, 0, 0, 9),
}


static func effects(buildings: Array[Dictionary], desks: Array[int]) -> Dictionary[int, Vector2]:
	var assigned: Dictionary[int, bool] = {}
	for index in desks:
		assigned[index] = true
	var result: Dictionary[int, Vector2] = {}
	var desk := 0
	for building in buildings:
		if not building.owned:
			continue
		var occupants: Array[int] = []
		var points := Vector4i(0, 0, 0, 2)
		for floor_index in building.levels.size():
			for item: Dictionary in building.levels[floor_index].objects:
				if not item.valid:
					continue
				var id: String = item["class"]
				if floor_index == 0 and id == "workplace":
					if assigned.has(desk):
						occupants.append(desk)
					desk += 1
				# These appliances supply points independently of room type.
				if item.contributes or id in ["sink", "kitchen_sink", "water_dispenser", "gumball_machine"]:
					points += SUPPLY.get(id, Vector4i.ZERO)
		var count := occupants.size()
		var sanitary := maxi(count - points.x, 0)
		var water := maxf(count * 0.75 - points.y, 0.0)
		var food := clampf((points.z - count) * 0.05, 0.0, 3.0)
		var comfort := clampf((points.w - count * 0.75) * 0.1, -1.0, 2.0)
		var drive := food + comfort - pow(sanitary, 1.3) * 0.1 - pow(water, 1.1) * 0.1
		var frustration := (2 if sanitary > 0 else 0) + (1 if water > 0 else 0)
		for index in occupants:
			result[index] = Vector2(drive, frustration if frustration > 0 else -1)
	return result


static func bonus(buildings: Array[Dictionary], employees: int) -> float:
	var desks: Array[int] = []
	desks.assign(range(employees))
	var per_desk := effects(buildings, desks)
	var total := 0.0
	for effect: Vector2 in per_desk.values():
		total += effect.x
	return total / per_desk.size() if not per_desk.is_empty() else 0.0
