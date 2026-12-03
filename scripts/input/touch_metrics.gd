extends RefCounted
## Converts a physical touch slop target to the active Godot viewport's units.

const REFERENCE_TOUCH_SLOP_DP := 8.0
const ANDROID_BASE_DPI := 160.0
const LARGE_TEXT_DELTA := 3


static func viewport_units_for_dp(viewport: Viewport, target_dp: float, fallback_units: float) -> float:
	if viewport == null or not OS.has_feature("mobile"):
		return fallback_units
	var dpi := float(DisplayServer.screen_get_dpi())
	var screen_size := DisplayServer.screen_get_size()
	var viewport_size := viewport.get_visible_rect().size
	var screen_short_edge := float(mini(screen_size.x, screen_size.y))
	var viewport_short_edge := minf(viewport_size.x, viewport_size.y)
	if dpi <= 0.0 or screen_short_edge <= 0.0 or viewport_short_edge <= 0.0:
		return fallback_units
	return target_dp * (dpi / ANDROID_BASE_DPI) * viewport_short_edge / screen_short_edge


static func safe_area_insets(viewport: Viewport) -> Vector4:
	if viewport == null or not OS.has_feature("mobile"):
		return Vector4.ZERO
	var screen_size := DisplayServer.screen_get_size()
	var viewport_size := viewport.get_visible_rect().size
	if screen_size.x <= 0 or screen_size.y <= 0 or viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		return Vector4.ZERO
	var safe_rect := DisplayServer.get_display_safe_area()
	return Vector4(
		maxf(0.0, float(safe_rect.position.x) / float(screen_size.x) * viewport_size.x),
		maxf(0.0, float(safe_rect.position.y) / float(screen_size.y) * viewport_size.y),
		maxf(0.0, float(screen_size.x - safe_rect.end.x) / float(screen_size.x) * viewport_size.x),
		maxf(0.0, float(screen_size.y - safe_rect.end.y) / float(screen_size.y) * viewport_size.y)
	)


static func drag_threshold(viewport: Viewport, fallback_viewport_units: float = 12.0) -> float:
	if viewport == null or not OS.has_feature("mobile"):
		return fallback_viewport_units
	var dpi := float(DisplayServer.screen_get_dpi())
	var screen_size := DisplayServer.screen_get_size()
	var viewport_size := viewport.get_visible_rect().size
	var screen_short_edge := float(mini(screen_size.x, screen_size.y))
	var viewport_short_edge := minf(viewport_size.x, viewport_size.y)
	if dpi <= 0.0 or screen_short_edge <= 0.0 or viewport_short_edge <= 0.0:
		return fallback_viewport_units
	var physical_pixels_per_dp := dpi / ANDROID_BASE_DPI
	var physical_pixels_per_viewport_unit := screen_short_edge / viewport_short_edge
	return clampf(REFERENCE_TOUCH_SLOP_DP * physical_pixels_per_dp / physical_pixels_per_viewport_unit, 4.0, 32.0)
