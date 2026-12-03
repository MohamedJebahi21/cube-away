class_name RemovalEffectPool
extends Node3D
## Small fixed pool of departure effects, reused without per-removal allocation.

const POOL_SIZE := 5
const PARTICLE_COUNT := 12
const NORMAL_LIFETIME := 0.28

var _emitters: Array[CPUParticles3D] = []
var _next_emitter := 0


func _ready() -> void:
	for index in POOL_SIZE:
		var emitter := CPUParticles3D.new()
		emitter.name = "RemovalBurst%d" % index
		emitter.amount = PARTICLE_COUNT
		emitter.one_shot = true
		emitter.explosiveness = 0.92
		emitter.lifetime = NORMAL_LIFETIME
		emitter.direction = Vector3.UP
		emitter.spread = 180.0
		emitter.initial_velocity_min = 1.0
		emitter.initial_velocity_max = 2.7
		emitter.gravity = Vector3(0.0, -4.0, 0.0)
		emitter.scale_amount_min = 0.035
		emitter.scale_amount_max = 0.065
		emitter.mesh = _particle_mesh()
		emitter.emitting = false
		add_child(emitter)
		_emitters.append(emitter)


func burst(world_position: Vector3, tint: Color, reduced_motion: bool = false, direction: Vector3 = Vector3.UP) -> void:
	if reduced_motion or _emitters.is_empty():
		return
	var emitter := _emitters[_next_emitter]
	_next_emitter = (_next_emitter + 1) % _emitters.size()
	emitter.emitting = false
	emitter.global_position = world_position
	emitter.direction = direction.normalized() if direction.length_squared() > 0.001 else Vector3.UP
	emitter.color = tint
	emitter.restart()


func _particle_mesh() -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.06, 0.06, 0.06)
	return mesh
