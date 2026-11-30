class_name Boost
extends Area2D

#Objeto recogible para mejora temporal
enum Tipo { DANO, CADENCIA, VELOCIDAD, CURACION }

const NOMBRES := {
	Tipo.DANO: "DAÑO",
	Tipo.CADENCIA: "CADENCIA",
	Tipo.VELOCIDAD: "VELOCIDAD",
	Tipo.CURACION: "CURACIÓN",
}

const COLORES := {
	Tipo.DANO: Color(1.0, 0.45, 0.25),
	Tipo.CADENCIA: Color(1.0, 0.85, 0.2),
	Tipo.VELOCIDAD: Color(0.35, 0.8, 1.0),
	Tipo.CURACION: Color(0.3, 1.0, 0.45),
}

const TEXTURAS := {
	Tipo.DANO: preload("res://graficos/objetos/boost_daño.png"),
	Tipo.CADENCIA: preload("res://graficos/objetos/boost_cadencia.png"),
	Tipo.VELOCIDAD: preload("res://graficos/objetos/boost_velocidad.png"),
	Tipo.CURACION: preload("res://graficos/objetos/boost_curacion.png"),
}

@export var tipo: Tipo = Tipo.DANO
@export var duracion := 15.0
@export var curacion := 30

#Movimiento vertical del objeto "boost"
@export var amplitud := 6.0
@export var frecuencia := 2.4

@onready var sprite: Sprite2D = $Sprite2D
@onready var brillo: Sprite2D = $Brillo

var _base_y := 0.0
var _tiempo := 0.0
var _recogido := false

#Aplica el aspecto correcto al boost seleccionado por el generador
func _ready() -> void:
	_base_y = sprite.position.y
	sprite.texture = TEXTURAS.get(tipo, sprite.texture)
	brillo.modulate = Color(COLORES[tipo], 0.8)
	body_entered.connect(_on_body_entered)

#Mantiene la animación hasta que se recoge el boost
func _process(delta: float) -> void:
	if _recogido:
		return
	_tiempo += delta
	sprite.position.y = _base_y + sin(_tiempo * frecuencia) * amplitud
	brillo.modulate.a = 0.65 + sin(_tiempo * 3.0) * 0.15

#Detecta la recogida y aplica el efecto que corresponda al tipo
func _on_body_entered(body: Node2D) -> void:
	if _recogido or not (body is Jugador):
		return
	var jugador := body as Jugador
	if jugador.vida == null or not jugador.vida.esta_vivo():
		return
	_recogido = true
	set_deferred("monitoring", false)
	if tipo == Tipo.CURACION:
		jugador.vida.curar(curacion)
	else:
		jugador.aplicar_boost(tipo, duracion)
	_animar_recogida()

#Animacion al recogerlo
func _animar_recogida() -> void:
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(sprite, "scale", sprite.scale * 1.6, 0.2)
	tween.tween_property(sprite, "modulate:a", 0.0, 0.25)
	tween.tween_property(sprite, "position:y", sprite.position.y - 12.0, 0.25)
	tween.tween_property(brillo, "modulate:a", 0.0, 0.2)
	tween.tween_property(brillo, "scale", brillo.scale * 1.4, 0.2)
	tween.finished.connect(queue_free)
