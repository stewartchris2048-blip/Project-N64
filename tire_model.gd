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

# Realistic-arcade tire: lateral force retains priority as the car approaches a
# broadside slide. Force is still capped by the friction circle.
static func arcade_force(vx: float, vy: float, requested_x: float, cap: float, lateral_scale: float, locked: bool, drift: bool) -> Vector2:
	if cap<=0.0:
		return Vector2.ZERO
	if locked:
		var slip := Vector2(-vx,-vy)
		return slip.normalized()*cap*(0.38 if drift else 0.76)*minf(slip.length()/1.8,1.0)
	var slip_angle: float = atan2(vy,maxf(absf(vx),2.5))
	var stiffness: float = 5.0 if drift else 7.0
	var lateral: float = -tanh(slip_angle*stiffness)*cap*clampf(lateral_scale,0.35,1.0)
	var budget_x: float = sqrt(maxf(cap*cap-lateral*lateral,0.0))
	return Vector2(clampf(requested_x,-budget_x,budget_x),lateral)
