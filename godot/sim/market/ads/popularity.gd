extends RefCounted


static func _limited(current: float, increment: float, cutoff: float, span: float) -> float:
	var excess := current + increment - cutoff
	if excess <= 0.0:
		return increment
	var factor := lerpf(1.0, 0.01, minf(1.0, excess / span))
	if current < cutoff:
		return ceilf(cutoff - current + excess * factor)
	return ceilf(increment * factor)


static func gain(project: Dictionary, amount: float, reputation: float, day: float,
		limiter_multiplier: float = 1.0) -> float:
	var release: float = project.get("release_date", -1.0)
	var sale_factor := 1.0
	if release >= 0.0:
		amount = roundf(amount * (float(project.rating) / 10.0))
		sale_factor = lerpf(1.0, 0.5, clampf((day - release - 30.0) / 100.0, 0.0, 1.0))
	var cutoff := reputation * limiter_multiplier + 5000.0
	var popularity: float = project.get("popularity", 0.0)
	var hype: float = project.get("moment_popularity", 0.0)
	project.popularity = popularity + _limited(popularity, ceilf(amount * 0.25), cutoff, 20000.0)
	amount = _limited(hype, amount, cutoff * 4.0, 80000.0)
	var age: float = project.get("time_sale_affector", 0.0)
	project.time_sale_affector = maxf(0.0, age - 0.5 * minf(5.0, amount / 2000.0) * sale_factor)
	project.popularity_fade = minf(1000.0, project.get("popularity_fade", 0.0) + floorf(amount * 0.25))
	project.popularity_fade_speed = maxf(0.0, project.get("popularity_fade_speed", 0.0) - floorf(amount * 0.1))
	project.moment_popularity = maxf(0.0, hype + amount)
	return amount


static func fade_before_release(project: Dictionary) -> void:
	if project.get("release_date", -1.0) >= 0.0 or project.get("moment_popularity", 0.0) <= 0.0:
		return
	var fade: float = project.get("popularity_fade", 0.0)
	if fade <= 0.0:
		var speed: float = project.get("popularity_decrease_speed", 0.0)
		project.moment_popularity = maxf(0.0, project.moment_popularity - floorf(speed))
		project.popularity_decrease_speed = speed + 0.75
	else:
		var speed: float = project.get("popularity_fade_speed", 0.0) + 1.0
		project.popularity_fade = maxf(0.0, fade - speed)
		project.popularity_fade_speed = speed if fade > speed else 0.0
		if fade <= speed:
			project.popularity_decrease_speed = 1.0
