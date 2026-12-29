class_name RrsSkillwayStickView
extends Node2D

const KNOB_RADIUS = 20

class Disc:
	extends TlcInkRect

	var hole = 0

	static func make(radius: int, disc_ink: int, inner_radius: int = 0) -> Disc:
		var disc = Disc.new()
		disc.hole = inner_radius
		disc.ink = disc_ink
		disc.place(Rect2i(-radius, -radius, radius * 2 + 1, radius * 2 + 1))
		return disc

	func covers(image_x: int, image_y: int) -> bool:
		var radius = rect.size.x / 2
		var distance = Vector2(image_x - radius, image_y - radius).length()
		return distance <= radius and distance >= hole

var ring = Node2D.new()
var knob = Node2D.new()

static func create(stick: TlcTouchStick) -> RrsSkillwayStickView:
	var view = RrsSkillwayStickView.new()
	view.name = "stick"
	view.use_parent_material = true
	var radius = int(stick.radius)
	view._add(view.ring, [Disc.make(radius + 6, RrsWorldPad.EDGE_INK, radius - 2), Disc.make(radius + 4, RrsWorldPad.FACE_INK, radius)])
	view._add(view.knob, [Disc.make(KNOB_RADIUS, RrsWorldPad.EDGE_INK), Disc.make(KNOB_RADIUS - 2, RrsWorldPad.FACE_INK)])
	view.follow(stick.center, stick.center)
	stick.moved.connect(view.follow)
	return view

func follow(center: Vector2, knob_point: Vector2) -> void:
	ring.position = center.round()
	knob.position = knob_point.round()

func _add(part: Node2D, discs: Array) -> void:
	part.use_parent_material = true
	add_child(part)
	for disc in discs:
		part.add_child(disc)
