extends RefCounted

# yearly_goal/implement_n_features_in_engine.lua:canPick queries a 2–4 month window.
func _windows(state: int) -> Array[int]:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1988
	rng.state = state
	var months: Array[int] = []
	for year in 12:
		months.append(rng.randi_range(2, 4))
	return months


func _restored(original: Dictionary, restored: Dictionary, size: int) -> Dictionary:
	return {
		"bytes": size,
		"time_exact": original.time == restored.time,
		"interest_exact": original.interest == restored.interest,
		"state_type": type_string(typeof(restored.state)),
		"state_exact": original.state == int(restored.state),
		"state_decimal": str(int(restored.state)),
		"next_windows": _windows(int(restored.state)),
	}


func run() -> Dictionary:
	var simulation := RandomNumberGenerator.new()
	simulation.seed = 1988
	var elapsed := 0.0
	for frame in 60:
		elapsed += (1.0 / 60.0) * 0.75
	var snapshot := {
		"time": elapsed,
		"interest": 50000 * 0.006666666666666666,
		"state": simulation.state,
	}
	var binary := var_to_bytes(snapshot)
	var json := JSON.stringify(snapshot, "", true, true)
	var presentation := RandomNumberGenerator.new()
	presentation.seed = 1988
	# game_convention_result_frame.lua:222 draws horizontal jitter.
	presentation.randi_range(-30, 30)
	var isolated := _windows(simulation.state)
	simulation.randi_range(-30, 30)
	return {
		"seed": simulation.seed,
		"state_decimal": str(snapshot.state),
		"uninterrupted": _windows(snapshot.state),
		"isolated_after_jitter": isolated,
		"shared_after_jitter": _windows(simulation.state),
		"json_full_precision": _restored(snapshot, JSON.parse_string(json), json.to_utf8_buffer().size()),
		"variant": _restored(snapshot, bytes_to_var(binary), binary.size()),
	}
