class_name Suspension
extends RefCounted
## A body on springs and dampers, one per wheel. Wheels follow the bumps in the
## ground; the body lags, dives under braking and leans in corners.
const K := 95.0                  # Spring, per kg: about 1.5 swings a second.
const C := 6.5                   # Damper, per kg.
var wheels: Array[Vector3] = []  # Where each wheel stands, relative to the body.
var lift: PackedFloat32Array = []   # How far each wheel is off its rest height, metres.
var heave := 0.0; var pitch := 0.0; var roll := 0.0
var _vh := 0.0; var _vp := 0.0; var _vr := 0.0
var _zz := 1.0; var _xx := 1.0
static var _road: FastNoiseLite
func _init(at: Array) -> void:
	for w in at: wheels.append(w); lift.append(0.0)
	_zz = 0.0; _xx = 0.0
	for w in wheels: _zz += w.z * w.z / wheels.size(); _xx += w.x * w.x / wheels.size()
	_zz = maxf(_zz, .2); _xx = maxf(_xx, .2)
## Height of the bumps at a point: small on tarmac with some potholes, large on soil.
static func bump(p: Vector3, soil: bool) -> float:
	if _road == null: _road = FastNoiseLite.new(); _road.seed = 4; _road.frequency = .35; _road.fractal_octaves = 3
	var n := _road.get_noise_2d(p.x, p.z)
	return n * .05 if soil else n * .012 - maxf(0.0, _road.get_noise_2d(p.x * .4 + 900.0, p.z * .4) - .38) * .16
## Accelerations are in m/s2: along is forward, side is towards the left.
func step(dt: float, along: float, side: float) -> void:
	dt = minf(dt, 1.0 / 30.0)
	var fh := 0.0; var fp := 0.0; var fr := 0.0
	for i in wheels.size():
		var w := wheels[i]
		var y := heave - pitch * w.z + roll * w.x - lift[i]; var v := _vh - _vp * w.z + _vr * w.x
		var f := -K * y - C * v
		fh += f; fp -= f * w.z; fr += f * w.x
	var n := float(wheels.size())
	_vh += fh / n * dt; _vp += (fp / n / _zz + along * .5 / _zz) * dt; _vr += (fr / n / _xx - side * .42 / _xx) * dt
	heave = clampf(heave + _vh * dt, -.12, .12); pitch = clampf(pitch + _vp * dt, -.12, .12); roll = clampf(roll + _vr * dt, -.14, .14)
