class_name AdManager
extends Node
## AdMob monetization adapter complying with Google Play & Better Ads Experience policies.
##
## Rules:
## 1. No unexpected full-screen interstitials (only at natural level completion boundaries).
## 2. Conservative frequency capping (at least 2 levels between interstitials).
## 3. Opt-in rewarded ads for hints.
## 4. Test ad unit IDs used by default.
## 5. Gracefully degrades to no-op when plugin is absent or device is offline.

signal rewarded_hint_completed()

# Official Google AdMob sample test ad unit IDs for Android
const TEST_INTERSTITIAL_ID := "ca-app-pub-3940256099942544/1033173712"
const TEST_REWARDED_ID := "ca-app-pub-3940256099942544/5224354917"

const LEVELS_BETWEEN_INTERSTITIALS := 2

var ads_enabled := false # Disabled until developer configures production IDs and enables monetization
# No provider is integrated, so no verified reward callback exists. Without this
# flag, enabling ads with a plugin present would leave HINT as a dead control.
var rewarded_callback_connected := false
var _levels_completed_since_ad := 0
var _is_plugin_available := false


func _ready() -> void:
	# Probe for standard Godot AdMob native plugin (e.g. Poing Studios or official bridge)
	if Engine.has_singleton("PoingGodotAdMob") or Engine.has_singleton("AdMob"):
		_is_plugin_available = true


## Called on natural level completion boundaries.
func on_level_completed() -> void:
	if not ads_enabled or not _is_plugin_available:
		return

	_levels_completed_since_ad += 1
	if _levels_completed_since_ad >= LEVELS_BETWEEN_INTERSTITIALS:
		_show_interstitial()
		_levels_completed_since_ad = 0


## Player-initiated opt-in rewarded ad for a hint.
func request_rewarded_hint() -> void:
	if not ads_enabled or not _is_plugin_available or not rewarded_callback_connected:
		# Without a provider that can report a verified reward, grant the hint
		# immediately instead of leaving the control unresponsive.
		rewarded_hint_completed.emit()
		return
	_show_rewarded()


func _show_interstitial() -> void:
	# Plugin hook placeholder
	pass


func _show_rewarded() -> void:
	# A provider must emit completion only from its verified reward callback.
	# Keep this inert until a real rewarded-ad plugin is connected.
	return
