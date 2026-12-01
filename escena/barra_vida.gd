class_name BarraVida
extends Node2D

#Barra de vida que sigue al enemigo y solo aparece tras el primer daño.
@export var ancho := 28.0
@export var alto := 3.0

@export var distancia := 30.0
@export var color_fondo := Color(0.05, 0.05, 0.05, 0.85)
@export var color_relleno := Color(0.9, 0.25, 0.25)

var _ratio := 1.0

#Se dibuja encima de los sprites cercanos y esta oculta hasta que reciba daño
func _ready() -> void:
	top_level = true
	z_index = 10
	visible = false

#Ancho y distancia al enemigo distintos por enemigo por el boss que es más grande
func configurar(ancho_: float, distancia_: float = 30.0) -> void:
	ancho = ancho_
	distancia = distancia_
	queue_redraw()

func actualizar(actual: float, maximo: float) -> void:
	_ratio = actual / maxf(maximo, 1.0)
	#Solo se ve si le falta vida
	visible = actual < maximo
	queue_redraw()

#Sigue al enemigo
func _process(_delta: float) -> void:
	var padre := get_parent() as Node2D
	if padre == null:
		return
	global_position = (padre.global_position + Vector2(0.0, distancia)).round()

#Posición y pintado de los rectángulos que forman la barra
func _draw() -> void:
	var origen := Vector2(-ancho * 0.5, 0.0)
	draw_rect(
		Rect2(origen - Vector2.ONE, Vector2(ancho + 2.0, alto + 2.0)),
		Color(0.0, 0.0, 0.0, 0.9)
	)
	draw_rect(Rect2(origen, Vector2(ancho, alto)), color_fondo)
	draw_rect(Rect2(origen, Vector2(ancho * _ratio, alto)), color_relleno)
