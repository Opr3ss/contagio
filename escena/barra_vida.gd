class_name BarraVida
extends Node2D

#Barra fina que sigue al enemigo y solo aparece tras el primer daño

@export var ancho := 28.0
@export var alto := 3.0
@export var color_fondo := Color(0.05, 0.05, 0.05, 0.85)
@export var color_relleno := Color(0.9, 0.25, 0.25)

var _ratio := 1.0

func _ready() -> void:
	#Ignora la escala del padre (el boss mide 6x) y se dibuja por encima
	top_level = true
	z_index = 10
	visible = false

func configurar(ancho_: float) -> void:
	ancho = ancho_
	queue_redraw()

func actualizar(actual: float, maximo: float) -> void:
	_ratio = clampf(actual / maximo, 0.0, 1.0) if maximo > 0.0 else 0.0
	visible = _ratio < 1.0
	queue_redraw()

func _process(_delta: float) -> void:
	var padre := get_parent() as Node2D
	if padre == null:
		return

	#24 px es la mitad visible del sprite base; se compensa la escala del boss
	var desplazamiento := 24.0 * padre.scale.y + 6.0
	global_position = (padre.global_position + Vector2(0.0, desplazamiento)).round()

func _draw() -> void:
	var origen := Vector2(-ancho * 0.5, 0.0)

	#Borde negro y fondo oscuro
	draw_rect(
		Rect2(origen - Vector2.ONE, Vector2(ancho + 2.0, alto + 2.0)),
		Color(0.0, 0.0, 0.0, 0.9)
	)
	draw_rect(Rect2(origen, Vector2(ancho, alto)), color_fondo)

	#Relleno proporcional a la vida restante
	draw_rect(Rect2(origen, Vector2(ancho * _ratio, alto)), color_relleno)
