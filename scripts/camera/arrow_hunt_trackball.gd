class_name ArrowHuntTrackball
extends RefCounted
## Quaternion trackball math for Arrow Hunt orbit controls.


static func rotate_pixels(orientation: Quaternion, delta: Vector2, speed_deg: float = 0.34) -> Quaternion:
	var yaw := Quaternion(Vector3.UP, deg_to_rad(-delta.x * speed_deg))
	var after_yaw := (yaw * orientation).normalized()
	var screen_right := (after_yaw * Vector3.RIGHT).normalized()
	var pitch := Quaternion(screen_right, deg_to_rad(-delta.y * speed_deg))
	return (pitch * after_yaw).normalized()


static func projection_axes(orientation: Quaternion) -> Dictionary:
	var q := orientation.normalized()
	return {"right": q * Vector3.RIGHT, "up": q * Vector3.UP, "forward": q * Vector3.BACK}


static func is_finite_orientation(orientation: Quaternion) -> bool:
	return is_finite(orientation.x) and is_finite(orientation.y) and is_finite(orientation.z) and is_finite(orientation.w) \
		and is_equal_approx(orientation.length(), 1.0)
