extends RefCounted
# Cada bloque: [posición, tamaño, color]. Cada caja: [posición, tamaño, masa, color]

const GRASS := "8fcf6b"
const CLAY := "d9a066"
const BRICK := "c9785a"
const GOAL := "f2d35e"

const LEVELS := [
	{"name": "1 · El jardín",
	"blocks": [[Vector3(0,-0.5,0), Vector3(14,1,12), GRASS], [Vector3(0,-0.5,-15), Vector3(14,1,12), GRASS],
		[Vector3(0,1.6,-24), Vector3(14,3.2,6), CLAY], [Vector3(-4.5,5.2,-27.5), Vector3(5,4,1), BRICK],
		[Vector3(4.5,5.2,-27.5), Vector3(5,4,1), BRICK], [Vector3(0,2.7,-33), Vector3(10,1,10), GOAL]],
	"boxes": [[Vector3(3,0.3,-2), Vector3(2,0.3,4.5), 6.0, "b5835a"], [Vector3(-3,0.8,-13), Vector3(1.4,1.4,1.4), 7.0, "f08a5d"],
		[Vector3(3,3.8,-22.5), Vector3(1,1,1), 4.0, "ef8fc0"]],
	"button": Vector3(-4,3.3,-22), "door": Vector3(0,5.2,-27.5), "goal": Vector3(0,3.2,-33), "checkpoint": Vector3(0,4.5,-23)},
	{"name": "2 · Las islas",
	"blocks": [[Vector3(0,-0.5,0), Vector3(10,1,10), GRASS], [Vector3(0,-0.5,-9), Vector3(3,1,3), CLAY],
		[Vector3(3,0.0,-14), Vector3(3,1,3), CLAY], [Vector3(0,0.5,-19), Vector3(3,1,3), CLAY],
		[Vector3(0,0.5,-26), Vector3(8,1,6), GRASS], [Vector3(0,2.5,-32), Vector3(8,3,6), BRICK],
		[Vector3(0,3.5,-42), Vector3(6,1,6), GOAL]],
	"boxes": [[Vector3(-2,1.6,-26), Vector3(1.2,1.2,1.2), 5.0, "5dc1b9"], [Vector3(2,4.2,-31), Vector3(2,0.3,5), 6.0, "b5835a"]],
	"button": null, "door": null, "goal": Vector3(0,4.0,-42), "checkpoint": Vector3(0,2.5,-25)},
	{"name": "3 · La torre",
	"blocks": [[Vector3(0,-0.5,0), Vector3(12,1,12), GRASS], [Vector3(0,1.5,-8), Vector3(12,3,4), CLAY],
		[Vector3(0,3.0,-12), Vector3(12,6,4), BRICK], [Vector3(-4,8,-14.5), Vector3(4,4,1), BRICK],
		[Vector3(4,8,-14.5), Vector3(4,4,1), BRICK], [Vector3(0,5.5,-19), Vector3(8,1,8), GOAL]],
	"boxes": [[Vector3(3,6.6,-11), Vector3(1,1,1), 4.0, "ef8fc0"]],
	"button": Vector3(-3,6.1,-11), "door": Vector3(0,8,-14.5), "goal": Vector3(0,6,-19), "checkpoint": Vector3(0,7,-11)},
]
