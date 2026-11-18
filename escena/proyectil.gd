class_name Proyectil
extends Area2D

#Jeringa automatica del jugador

@export var velocidad := 420.0
@export var dano := 20
@export var duracion := 1.5

var _direccion := Vector2.RIGHT
var _vida_restante := 1.5
var _usado := false

@onready var _forma: CollisionShape2D = $CollisionShape2D

#Consulta reutilizada para detectar solapes que body_entered puede no avisar
#(por ejemplo, cuando la jeringa aparece ya dentro de un enemigo pegado)
var _consulta: PhysicsShapeQueryParameters2D

func _ready() -> void:
	add_to_group("proyectiles")
	body_entered.connect(_on_body_entered)
	_vida_restante = duracion

	_consulta = PhysicsShapeQueryParameters2D.new()
	_consulta.shape = _forma.shape
	_consulta.collision_mask = 2
	_consulta.collide_with_bodies = true

func configurar(direccion: Vector2, dano_: int, velocidad_: float) -> void:
	_direccion = direccion.normalized()
	dano = dano_
	velocidad = velocidad_
	rotation = _direccion.angle()
	_vida_restante = duracion

func _physics_process(delta: float) -> void:
	if _usado:
		return

	global_position += _direccion * velocidad * delta
	_vida_restante -= delta

	if _vida_restante <= 0.0:
		queue_free()
		return

	_comprobar_solape()

#Comprueba el solape con el hitbox real del enemigo. Es mas fiable que
#body_entered cuando el proyectil nace pegado o roza con muy poco margen
func _comprobar_solape() -> void:
	_consulta.transform = _forma.global_transform
	var resultados := get_world_2d().direct_space_state.intersect_shape(_consulta, 8)

	for resultado in resultados:
		var enemigo := resultado.collider as Enemigo
		if enemigo != null:
			_golpear(enemigo)
			return

func _golpear(enemigo: Enemigo) -> void:
	if _usado:
		return

	_usado = true
	enemigo.recibir_dano(dano, global_position)
	queue_free()

func _on_body_entered(body: Node2D) -> void:
	if _usado:
		return

	#Los enemigos reciben daño; los arboles/arbustos solo paran la jeringa
	if body is Enemigo:
		_golpear(body)
	else:
		_usado = true
		queue_free()
