class_name Jugador
extends CharacterBody2D

signal secuencia_muerte_terminada
signal subio_nivel(nivel: int)
signal experiencia_cambiada(xp: float, siguiente: float)

const VELOCIDAD = 200.0

#Al tocar un enemigo el jugador se mueve mas lento
@export var factor_ralentizacion := 0.8

#Ataque melee
@export var dano_melee := 25
@export var cooldown_melee := 0.5
@export var alcance_melee := 22.0

#Jeringa automatica
@export var escena_proyectil: PackedScene
@export var intervalo_disparo := 1.5
@export var alcance_disparo := 320.0
@export var dano_proyectil := 20
@export var velocidad_proyectil := 420.0

#Cinematica de muerte
@export var duracion_muerte := 1.5
#La pose de muerte se reproduce a camara lenta: dura el triple
@export var pausa_antes_gameover := 1.8
@export var velocidad_muerte := 0.33
@export var color_muerte := Color(0.35, 0.35, 0.35)

#Multiplicadores de los boosts temporales
@export_group("Boosts")
@export var multiplicador_dano_boost := 2.0
#El intervalo de disparo se multiplica por este factor (menos = dispara mas rapido)
@export var factor_cadencia_boost := 0.5
@export var multiplicador_velocidad_boost := 1.35

#Progresion permanente: se aplica encima de los valores base, que no se tocan
@export_group("Progresion")
@export var incremento_dano_por_nivel := 0.04
@export var reduccion_cadencia_por_nivel := 0.025
#Suelo del multiplicador de cadencia (0.6 = como mucho dispara 1.6x mas rapido)
@export var cadencia_minima := 0.6

#Referencia al nodo de la animación
@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D

#Detecta enemigos en contacto (no bloquean el movimiento)
@onready var detector_enemigos: Area2D = $DetectorEnemigos

@onready var camara: Camera2D = $Camera2D

@onready var vida: Vida = $Vida
@onready var golpe: Area2D = $Golpe
@onready var temporizador_disparo: Timer = $TemporizadorDisparo

#Enemigos que estan tocando el detector
var enemigos_en_contacto := 0

#Ultima direccion de movimiento (para el melee y la jeringa)
var _ultima_direccion := Vector2.DOWN
var _puede_atacar := true
#True mientras se reproduce la pose de golpe melee
var _atacando := false
#Enemigos ya golpeados en el swing actual (evita dobles golpes)
var _enemigos_golpeados: Array[Enemigo] = []

#Boost activo (-1 = ninguno) y tiempo que le queda
var _boost_tipo := -1
var _boost_restante := 0.0

#Nivel permanente (se lee de Progresion al arrancar)
var _nivel := 1

#Parpadeo al recibir daño: se reutiliza para que varios golpes seguidos no
#creen tweens compitiendo por el mismo canal de alpha
var _tween_parpadeo: Tween = null

func _ready() -> void:
	#Progresion permanente: el nivel se lee del perfil al arrancar
	_nivel = Progresion.nivel()
	#Los limites viven en Limites, no en la escena
	Limites.aplicar_limites_camara(camara)
	detector_enemigos.body_entered.connect(_on_detector_enemigos_body_entered)
	detector_enemigos.body_exited.connect(_on_detector_enemigos_body_exited)
	golpe.body_entered.connect(_on_golpe_body_entered)
	temporizador_disparo.timeout.connect(_disparar)
	_refrescar_intervalo_disparo()
	vida.murio.connect(_on_vida_murio)
	animated_sprite.animation_finished.connect(_on_animacion_terminada)
	
	#Cono de golpe de 90 grados hacia donde mira el jugador
	var radio_golpe := alcance_melee + 8.0
	var forma_golpe := ConvexPolygonShape2D.new()
	var puntos := PackedVector2Array()
	puntos.append(Vector2.ZERO)
	puntos.append(Vector2(cos(deg_to_rad(45.0)), sin(deg_to_rad(45.0))) * radio_golpe)
	puntos.append(Vector2(cos(deg_to_rad(-45.0)), sin(deg_to_rad(-45.0))) * radio_golpe)
	forma_golpe.points = puntos
	($Golpe.get_node("CollisionShape2D") as CollisionShape2D).shape = forma_golpe
	
	#Efecto visual de slash (procedural, sin asset externo)
	var slash := Line2D.new()
	slash.name = "Slash"
	slash.width = 6.0
	slash.default_color = Color(1.0, 0.95, 0.6, 0.9)
	slash.visible = false
	for i in range(8):
		var a := deg_to_rad(-45.0 + 90.0 * float(i) / 7.0)
		slash.add_point(Vector2(cos(a), sin(a)) * 24.0)
	add_child(slash)

func _on_detector_enemigos_body_entered(_body: Node2D) -> void:
	enemigos_en_contacto += 1

func _on_detector_enemigos_body_exited(_body: Node2D) -> void:
	enemigos_en_contacto = maxi(enemigos_en_contacto - 1, 0)

#Movimiento
func _physics_process(delta: float) -> void:
	_actualizar_boost(delta)
	
	var entrada := Vector2(
		Input.get_axis("izquierda", "derecha"),
		Input.get_axis("arriba", "abajo")
	)
	
	#Al tocar un enemigo se ralentiza
	var velocidad_actual := VELOCIDAD * _factor_velocidad()
	if enemigos_en_contacto > 0:
		velocidad_actual *= factor_ralentizacion
	
	if entrada != Vector2.ZERO:
		#Normalizado para que no aumente la velocidad en diagonal
		velocity = entrada.normalized() * velocidad_actual
		_ultima_direccion = entrada.normalized()
	else:
		velocity.x = move_toward(velocity.x, 0.0, VELOCIDAD)
		velocity.y = move_toward(velocity.y, 0.0, VELOCIDAD)
	
	#Mueve al personaje y procesa los choques
	move_and_slide()
	
	#Limites mapa
	position = Limites.limitar(position)
	
	#Animacion segun la entrada (no la velocidad, para que no parpadee contra las paredes)
	#Durante el golpe melee se mantiene la pose de ataque
	if not _atacando:
		Animaciones.reproducir(animated_sprite, Animaciones.de_direccion(entrada, true))
	
	if Input.is_action_just_pressed("atacar"):
		_atacar()

#--- Boosts temporales ---

#Un solo boost a la vez: el nuevo sustituye al anterior; el mismo refresca el tiempo
func aplicar_boost(tipo: int, duracion: float) -> void:
	if _boost_tipo != tipo:
		_quitar_boost()
	_boost_tipo = tipo
	_boost_restante = duracion
	if tipo == Boost.Tipo.CADENCIA:
		_refrescar_intervalo_disparo()

func _quitar_boost() -> void:
	if _boost_tipo < 0:
		return
	var era_cadencia := _boost_tipo == Boost.Tipo.CADENCIA
	_boost_tipo = -1
	_boost_restante = 0.0
	if era_cadencia:
		_refrescar_intervalo_disparo()

func _actualizar_boost(delta: float) -> void:
	if _boost_tipo < 0:
		return
	_boost_restante -= delta
	if _boost_restante <= 0.0:
		_quitar_boost()

func _refrescar_intervalo_disparo() -> void:
	var factor_boost := factor_cadencia_boost if _boost_tipo == Boost.Tipo.CADENCIA else 1.0
	temporizador_disparo.wait_time = intervalo_disparo * factor_boost * _factor_cadencia_nivel()
	temporizador_disparo.start()

func _factor_velocidad() -> float:
	return multiplicador_velocidad_boost if _boost_tipo == Boost.Tipo.VELOCIDAD else 1.0

#Multiplicadores permanentes por nivel
func _factor_dano_nivel() -> float:
	return 1.0 + incremento_dano_por_nivel * float(_nivel - 1)

func _factor_cadencia_nivel() -> float:
	return maxf(1.0 - reduccion_cadencia_por_nivel * float(_nivel - 1), cadencia_minima)

func _factor_dano() -> float:
	var factor_boost := multiplicador_dano_boost if _boost_tipo == Boost.Tipo.DANO else 1.0
	return factor_boost * _factor_dano_nivel()

#Lo consulta el HUD; devuelve {} si no hay boost activo
func info_boost() -> Dictionary:
	if _boost_tipo < 0:
		return {}
	return {"tipo": _boost_tipo, "restante": _boost_restante}

#--- Progresion permanente ---

#La llama el enemigo al morir (Enemigo._morir). La XP vive en Progresion,
#fuera de partida.save, asi que no se pierde al morir ni al reiniciar
func agregar_experiencia(cantidad: int) -> void:
	if cantidad <= 0:
		return
	
	var info := Progresion.agregar_xp(float(cantidad))
	if int(info["nivel"]) > _nivel:
		_nivel = int(info["nivel"])
		#El nuevo multiplicador de cadencia se aplica al temporizador en curso
		_refrescar_intervalo_disparo()
		subio_nivel.emit(_nivel)
	
	experiencia_cambiada.emit(float(info["xp"]), float(info["siguiente"]))

#Lo consulta el HUD
func info_nivel() -> Dictionary:
	var nivel_actual := _nivel if _nivel > 0 else Progresion.nivel()
	return {
		"nivel": nivel_actual,
		"xp": Progresion.xp_en_nivel(),
		"siguiente": Progresion.xp_para_siguiente(),
	}

#Devuelve true si el golpe entra (los i-frames viven en Vida)
func recibir_dano(cantidad := 1, _desde := Vector2.ZERO) -> bool:
	if not vida.recibir(cantidad):
		return false
	
	#Al morir ya hay otro tween para el fade
	if vida.esta_vivo():
		_parpadear()
	
	return true

func _parpadear() -> void:
	if _tween_parpadeo != null and _tween_parpadeo.is_valid():
		_tween_parpadeo.kill()
	
	_tween_parpadeo = create_tween()
	_tween_parpadeo.tween_property(animated_sprite, "modulate:a", 0.3, 0.08)
	_tween_parpadeo.tween_property(animated_sprite, "modulate:a", 1.0, 0.08)
	_tween_parpadeo.set_loops(3)

func _atacar() -> void:
	if not _puede_atacar or not vida.esta_vivo():
		return
	
	_puede_atacar = false
	_atacando = true
	_enemigos_golpeados.clear()
	
	golpe.position = Vector2.ZERO
	golpe.rotation = _ultima_direccion.angle()
	golpe.monitoring = true
	
	#Asegura que todos los enemigos ya solapados reciban el golpe
	await get_tree().physics_frame
	if not vida.esta_vivo():
		golpe.monitoring = false
		return
	for body in golpe.get_overlapping_bodies():
		_on_golpe_body_entered(body)
	
	#Pose de golpe melee: dura todo el cooldown
	animated_sprite.speed_scale = 1.0 / cooldown_melee
	animated_sprite.play(Animaciones.de_direccion_ataque(_ultima_direccion, true))
	
	#Efecto visual de slash
	if has_node("Slash"):
		var slash := $Slash as Node2D
		slash.visible = true
		slash.rotation = _ultima_direccion.angle()
		slash.scale = Vector2.ONE
		slash.modulate.a = 1.0
		var tween_slash := create_tween()
		tween_slash.tween_property(slash, "scale", Vector2(1.3, 1.3), 0.15)
		tween_slash.parallel().tween_property(slash, "modulate:a", 0.0, 0.15)
		tween_slash.tween_callback(func():
			slash.visible = false
			slash.scale = Vector2.ONE
		)
	
	#Golpe visual corto (squash)
	var tween := create_tween()
	tween.tween_property(animated_sprite, "scale", Vector2(1.12, 0.92), 0.06)
	tween.tween_property(animated_sprite, "scale", Vector2.ONE, 0.1)
	
	await get_tree().create_timer(0.1).timeout
	golpe.monitoring = false
	await get_tree().create_timer(cooldown_melee).timeout
	_puede_atacar = true

func _on_golpe_body_entered(body: Node2D) -> void:
	if not (body is Enemigo):
		return
	if body in _enemigos_golpeados:
		return
	_enemigos_golpeados.append(body)
	(body as Enemigo).recibir_dano(int(round(dano_melee * _factor_dano())), global_position)

func _disparar() -> void:
	if not vida.esta_vivo() or escena_proyectil == null:
		return
	
	var direccion := _direccion_disparo()
	var proyectil := escena_proyectil.instantiate()
	get_parent().add_child(proyectil)
	proyectil.configurar(direccion, int(round(dano_proyectil * _factor_dano())), velocidad_proyectil)
	#Nace cerca del jugador: si naciera mas alla del enemigo pegado (18 px) la
	#jeringa aparecia detras de el y lo atravesaba sin tocarlo
	proyectil.global_position = global_position + direccion * 6.0

#Apunta al enemigo mas cercano dentro del alcance; si no hay, hacia donde mira
func _direccion_disparo() -> Vector2:
	var mejor_centro := Vector2.ZERO
	var mejor_distancia := alcance_disparo
	var encontrado := false
	
	for nodo in get_tree().get_nodes_in_group("enemigos"):
		var enemigo := nodo as Enemigo
		if enemigo == null or enemigo.vida == null or not enemigo.vida.esta_vivo():
			continue
		
		#Se apunta al centro del hitbox, no al origen del sprite (esta desplazado)
		var centro := enemigo.centro_colision()
		var distancia := global_position.distance_to(centro)
		if distancia < mejor_distancia:
			mejor_centro = centro
			mejor_distancia = distancia
			encontrado = true
	
	if encontrado:
		return (mejor_centro - global_position).normalized()
	
	return _ultima_direccion

func _on_animacion_terminada() -> void:
	if String(animated_sprite.animation).begins_with("ataque_"):
		_atacando = false
		animated_sprite.speed_scale = 1.0

func _on_vida_murio() -> void:
	Guardado.borrar()
	_quitar_boost()
	set_physics_process(false)
	detector_enemigos.set_deferred("monitoring", false)
	temporizador_disparo.stop()
	$CollisionShape2D.set_deferred("disabled", true)
	
	if _tween_parpadeo != null and _tween_parpadeo.is_valid():
		_tween_parpadeo.kill()
	animated_sprite.modulate = Color.WHITE
	animated_sprite.scale = Vector2.ONE
	
	_iniciar_secuencia_muerte()

func _iniciar_secuencia_muerte() -> void:
	#Detiene el mundo: spawner, enemigos y proyectiles
	var nivel := get_node_or_null("../..") as Node2D
	var generador := nivel.get_node_or_null("Generador") if nivel != null else null
	if generador != null and generador.has_method("detener"):
		generador.detener()
	
	var generador_boost := nivel.get_node_or_null("GeneradorBoost") if nivel != null else null
	if generador_boost != null and generador_boost.has_method("detener"):
		generador_boost.detener()
	
	for proyectil in get_tree().get_nodes_in_group("proyectiles"):
		if is_instance_valid(proyectil):
			proyectil.queue_free()
	
	#Recolecta todo lo visible excepto el jugador (sin contenedores, para que
	#cada objeto se encoja en su sitio)
	var objetivos: Array[Node] = []
	if nivel != null:
		var mapa := nivel.get_node_or_null("Mapa")
		if mapa != null and is_instance_valid(mapa):
			objetivos.append(mapa)
		
		var decoracion := nivel.get_node_or_null("Decoracion")
		if decoracion != null:
			for hijo in decoracion.get_children():
				if is_instance_valid(hijo):
					objetivos.append(hijo)
		
		var entidades := nivel.get_node_or_null("Entidades")
		if entidades != null:
			for hijo in entidades.get_children():
				if not is_instance_valid(hijo) or hijo == self:
					continue
				objetivos.append(hijo)
				#La barra de vida es top_level: no se escala con el enemigo
				for sub in hijo.get_children():
					if sub is BarraVida and is_instance_valid(sub):
						objetivos.append(sub)
	
	#Tween paralelo: gris + encoger hasta desaparecer
	var tween := create_tween()
	tween.set_parallel(true)
	for obj in objetivos:
		if not is_instance_valid(obj):
			continue
		if obj is CanvasItem:
			tween.tween_property(obj, "modulate", Color(color_muerte.r, color_muerte.g, color_muerte.b, 0.0), duracion_muerte)
		if obj is Node2D:
			tween.tween_property(obj, "scale", Vector2.ZERO, duracion_muerte).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	
	await tween.finished
	
	#Pose de muerte cuando ya esta solo (a camara lenta)
	animated_sprite.speed_scale = velocidad_muerte
	animated_sprite.play(Animaciones.animacion_muerte(_ultima_direccion, true))
	
	await get_tree().create_timer(pausa_antes_gameover).timeout
	animated_sprite.speed_scale = 1.0
	secuencia_muerte_terminada.emit()
