extends RefCounted
# Isotropic sliding friction with a load-sensitive combined-slip brush transition.
# Fiala-inspired polynomial, not a fitted Pacejka or measured tire data set.
static func capacity(load: float, mu: float) -> float:
	if load<=0.0:
		return 0.0
	return mu*load*clampf(pow(maxf(load,100.0)/3800.0,-0.09),0.76,1.16)

static func force(vx: float, vy: float, rim: float, cap: float, sliding_ratio: float, cy: float) -> Vector2:
	if cap<=0.0:
		return Vector2.ZERO
	var relative := Vector2(rim-vx,-vy)
	var denom: float = maxf(maxf(absf(vx),absf(rim)),2.5)
	var demand := Vector2(relative.x*13.0,relative.y*cy)/denom
	var q: float = demand.length()
	if q<0.000001:
		return Vector2.ZERO
	var adhesion: float = 1.0-pow(1.0-minf(q/3.0,1.0),3.0)
	var transition: float = smoothstep(1.5,4.5,q)
	var magnitude: float = cap*adhesion*lerpf(1.0,sliding_ratio,transition)
	var direction: Vector2 = demand.normalized().lerp(relative.normalized(),transition).normalized()
	return direction*magnitude
