class_name Boost
extends Area2D

#Objeto recogible que da una mejora temporal al jugador.
#Solo hay un boost activo a la vez: recoger otro sustituye al anterior.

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

#Cada tipo usa su propio png; boost.png queda como imagen por defecto
const TEXTURAS := {
	Tipo.DANO: preload("res://graficos/objetos/boost_daño.png"),
	Tipo.CADENCIA: preload("res://graficos/objetos/boost_cadencia.png"),
	Tipo.VELOCIDAD: preload("res://graficos/objetos/boost_velocidad.png"),
	Tipo.CURACION: preload("res://graficos/objetos/boost_curacion.png"),
}

@export var tipo: Tipo = Tipo.DANO
@export var duracion := 15.0
#Vida que recupera el boost de curacion (los demas ignoran este valor)
@export var curacion := 30

#Balanceo vertical del sprite (no mueve la hitbox)
@export var amplitud := 6.0
@export var frecuencia := 2.4

@onready var sprite: Sprite2D = $Sprite2D
@onready var brillo: Sprite2D = $Brillo

var _base_y := 0.0
var _tiempo := 0.0
var _recogido := false

func _ready() -> void:
	_base_y = sprite.position.y
	sprite.texture = TEXTURAS.get(tipo, sprite.texture)
	var color := color_tipo()
	brillo.modulate = Color(color.r, color.g, color.b, 0.8)
	body_entered.connect(_on_body_entered)

func _process(delta: float) -> void:
	if _recogido:
		return
	_tiempo += delta
	sprite.position.y = _base_y + sin(_tiempo * frecuencia) * amplitud
	#Latido del brillo para que se vea desde lejos
	brillo.modulate.a = 0.65 + sin(_tiempo * 3.0) * 0.15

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

#Animacion simple al recogerlo: crece, sube y se desvanece
func _animar_recogida() -> void:
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(sprite, "scale", sprite.scale * 1.6, 0.2)
	tween.tween_property(sprite, "modulate:a", 0.0, 0.25)
	tween.tween_property(sprite, "position:y", sprite.position.y - 12.0, 0.25)
	tween.tween_property(brillo, "modulate:a", 0.0, 0.2)
	tween.tween_property(brillo, "scale", brillo.scale * 1.4, 0.2)
	tween.finished.connect(queue_free)

func nombre_tipo() -> String:
	return NOMBRES.get(tipo, "BONUS")

func color_tipo() -> Color:
	return COLORES.get(tipo, Color.WHITE)
