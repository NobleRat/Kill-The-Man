extends MeshTexture
## The existing Body sprite draws a single textured mesh. Cut lines follow overlapping
## plates in the first idle cell. Only the flame and torso use the animated cells.

const Pose := preload("res://player/walk_pose.gd")
enum Part { FAR_THIGH, FAR_SHIN, FAR_BOOT, NEAR_THIGH, NEAR_SHIN, NEAR_BOOT,
	FIST, COAT, CHEST, ARM, GAUNTLET, SHOULDER }

var _points := PackedVector2Array()
var _joints := PackedInt32Array()
var _vertices := PackedVector2Array()
var _bones: Array[Transform2D] = []


func _init(atlas: Texture2D, flame: Vector2) -> void:
	base_texture = atlas
	image_size = Vector2i(314, 320)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array()
	arrays[Mesh.ARRAY_COLOR] = PackedColorArray()
	arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array()
	_piece(arrays, Part.COAT, [146,197, 194,189, 207,229, 201,256, 197,248,
		177,281, 173,258, 155,284, 158,241, 155,222], 0.76)
	for leg in 2:
		var bone := 3 * leg
		var light := 0.66 if leg == 0 else 1.0
		# The boot sits under the flared bottom of the greave.
		_piece(arrays, bone, [212,235, 228,224, 242,235, 236,279, 230,291, 219,287, 208,257], light * 0.84)
		_piece(arrays, bone + 2, [213,309, 270,310, 270,314, 213,314], 0.22, Vector2.ZERO, true)
		_piece(arrays, bone + 2, [211,315, 214,296, 219,283, 235,279, 246,290,
			275,309, 275,314], light)
		_piece(arrays, bone + 1, [207,242, 217,237, 232,227, 243,237, 240,261,
			238,279, 240,284, 228,293, 218,289, 217,277, 207,259], light)
		_piece(arrays, bone + 1, [214,234, 233,222, 243,235, 238,252, 218,246], light)
	_piece(arrays, Part.FIST, [204,126, 222,120, 233,135, 258,137, 258,174, 225,175, 201,159], 0.94)
	_piece(arrays, Part.COAT, [154,168, 197,166, 219,191, 232,206, 248,234,
		217,214, 204,210, 205,228, 192,254, 179,231, 177,209, 162,244,
		153,226, 134,231, 90,267, 99,244, 118,217, 137,195])
	_piece(arrays, Part.CHEST, [132,1, 246,1, 246,112, 233,138, 210,146, 200,168,
		210,184, 192,196, 172,183, 146,178, 153,161, 139,148, 141,104, 130,75], 1.0, flame)
	_piece(arrays, Part.ARM, [108,135, 124,112, 150,119, 147,143, 113,173, 98,158])
	_piece(arrays, Part.GAUNTLET, [86,164, 99,142, 118,152, 128,159, 119,184, 129,197,
		125,211, 111,218, 95,211, 94,188])
	_piece(arrays, Part.SHOULDER, [105,122, 115,94, 135,92, 143,74, 163,94, 168,123,
		150,134, 111,144])
	_vertices = _points.duplicate()
	_bones.resize(Part.size())
	arrays[Mesh.ARRAY_VERTEX] = _vertices
	mesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_FLAG_USE_DYNAMIC_UPDATE)


func _piece(arrays: Array, bone: int, xy: Array, light := 1.0, cell := Vector2.ZERO, sole := false) -> void:
	var polygon := PackedVector2Array()
	for i in range(0, xy.size(), 2):
		var point := Vector2(xy[i], xy[i + 1])
		polygon.append(point)
		_joints.append(bone)
		# Give the curved boot art a continuous dark sole along its contact line.
		var uv := Vector2(231, 304) if sole else point + cell
		arrays[Mesh.ARRAY_TEX_UV].append(uv / base_texture.get_size())
		arrays[Mesh.ARRAY_COLOR].append(Color(light, light, light))
	for index in Geometry2D.triangulate_polygon(polygon):
		arrays[Mesh.ARRAY_INDEX].append(_points.size() + index)
	_points.append_array(polygon)


func pose(p: Pose) -> void:
	for leg in 2:
		var boot := p.boots[leg]
		var knee := p.knees[leg]
		_bones[3 * leg] = _link(Vector2(226, 239), Vector2(226, 279), p.hips[leg], knee, 1.25)
		_bones[3 * leg + 1] = _link(Vector2(226, 237), Vector2(228, 290), knee, boot.origin)
		_bones[3 * leg + 2] = boot.translated_local(-Pose.REST[0])
	_bones[Part.FIST] = p.trunk * _pivot(Vector2(211, 132), 0.31 * p.swing)
	_bones[Part.COAT] = p.trunk * _pivot(Pose.BELT, 0.05 * p.swing)
	_bones[Part.CHEST] = p.trunk
	_bones[Part.ARM] = _link(Pose.SHOULDER, Vector2(110, 160), p.shoulder, p.elbow)
	_bones[Part.GAUNTLET] = _link(Vector2(110, 160), Pose.GRIP, p.elbow, p.grip)
	var pauldron := p.trunk * _pivot(Pose.SHOULDER, -0.10 * p.swing)
	_bones[Part.SHOULDER] = pauldron.translated((p.shoulder - p.trunk * Pose.SHOULDER) * 0.5)
	for i in _points.size():
		_vertices[i] = _bones[_joints[i]] * _points[i]
	mesh.surface_update_vertex_region(0, 0, _vertices.to_byte_array())


static func _pivot(center: Vector2, angle: float) -> Transform2D:
	return Transform2D(angle, center - center.rotated(angle))


static func _link(from: Vector2, to: Vector2, start: Vector2, end: Vector2, width := 1.0) -> Transform2D:
	# Stretch along the joint axis only. Keep the width of the armor constant.
	var axis := to - from
	var span := end - start
	var along := Transform2D(span.angle(), Vector2(span.length() / axis.length(), width), 0.0, start)
	return along * Transform2D(-axis.angle(), Vector2.ZERO).translated_local(-from)
