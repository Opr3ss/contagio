extends CanvasLayer

#Barra de vida grande abajo y pantalla de Game Over

#Colores de la barra segun la vida restante
@export var color_alto := Color(0.25, 0.85, 0.35)
@export var color_medio := Color(1.0, 0.6, 0.1)
@export var color_bajo := Color(0.9, 0.15, 0.2)
@export var umbral_medio := 0.5
@export var umbral_bajo := 0.2

@onready var barra: ProgressBar = $BarraVida
@onready var game_over: Control = $GameOver
@onready var nivel_completado: Control = $NivelCompletado
@onready var temporizador: Label = $Temporizador
@onready var indicador_boost: Label = $IndicadorBoost
@onready var barra_xp: ProgressBar = $BarraXP
@onready var nivel_label: Label = $NivelLabel

#Duracion del nivel en segundos. El temporizador empieza aqui y cuenta hacia atras
@export var duracion_nivel := 300.0

signal tiempo_cumplido

var _jugador: Node = null
var _terminado := false
var _tiempo: float = 0.0
var _evento_disparado := false

func _ready() -> void:
	_jugador = get_tree().get_first_node_in_group("jugador")
	game_over.visible = false
	nivel_completado.visible = false
	indicador_boost.visible = false
	_tiempo = duracion_nivel
	_actualizar_temporizador()

	if _jugador != null:
		_jugador.vida.cambio.connect(_on_vida_cambio)
		_jugador.vida.murio.connect(_on_jugador_murio)
		_on_vida_cambio(_jugador.vida.actual, _jugador.vida.maximo)
		_conectar_progresion()

	_actualizar_nivel()
	_restaurar_guardado()

func _on_vida_cambio(actual: int, maximo: int) -> void:
	barra.max_value = maximo
	barra.value = actual
	_actualizar_color(actual, maximo)

func _actualizar_color(actual: int, maximo: int) -> void:
	var ratio := 0.0
	if maximo > 0:
		ratio = float(actual) / float(maximo)
	
	var color := color_alto
	if ratio <= umbral_bajo:
		color = color_bajo
	elif ratio <= umbral_medio:
		color = color_medio
	
	var estilo := barra.get_theme_stylebox("fill")
	if estilo is StyleBoxFlat:
		(estilo as StyleBoxFlat).bg_color = color
		barra.queue_redraw()

func _on_jugador_murio() -> void:
	Guardado.borrar()
	_terminado = true
	indicador_boost.visible = false
	barra_xp.visible = false
	nivel_label.visible = false

	#Espera a que termine la cinemática de muerte del jugador
	if _jugador != null and _jugador.has_signal("secuencia_muerte_terminada"):
		await _jugador.secuencia_muerte_terminada

	await get_tree().create_timer(0.2).timeout

	barra.visible = false
	game_over.visible = true
	get_tree().paused = true

func esta_terminado() -> bool:
	return _terminado

func _process(delta: float) -> void:
	if _terminado:
		return
	if get_tree().paused:
		return
	_tiempo = maxf(_tiempo - delta, 0.0)
	_actualizar_temporizador()
	_actualizar_indicador_boost()
	if not _evento_disparado and _tiempo <= 0.0:
		_evento_disparado = true
		tiempo_cumplido.emit()
		_on_tiempo_cumplido()

#Se acabo el tiempo: congela el juego y muestra el cartel de nivel completado
func _on_tiempo_cumplido() -> void:
	_terminado = true
	temporizador.visible = false
	barra.visible = false
	indicador_boost.visible = false
	barra_xp.visible = false
	nivel_label.visible = false
	nivel_completado.visible = true
	get_tree().paused = true

func _actualizar_temporizador() -> void:
	var total := int(ceil(_tiempo))
	var minutos := total / 60
	var segundos := total % 60
	temporizador.text = "%02d:%02d" % [minutos, segundos]

#Datos del HUD que se guardan junto a la partida
func datos_guardado() -> Dictionary:
	return {
		"tiempo_restante": _tiempo,
		"nivel_completado": nivel_completado.visible,
	}

#Si la partida guardada estaba en la pantalla de nivel completado, se vuelve
#a mostrar esa pantalla con las mismas opciones al iniciar el juego
func _restaurar_guardado() -> void:
	var datos := Guardado.leer()
	if datos.is_empty():
		return
	
	if datos.has("tiempo_restante"):
		_tiempo = clampf(float(datos["tiempo_restante"]), 0.0, duracion_nivel)
		_actualizar_temporizador()
	
	if bool(datos.get("nivel_completado", false)):
		_on_tiempo_cumplido()

#Indicador pequeno encima de la barra de vida con el boost activo
func _actualizar_indicador_boost() -> void:
	if _jugador == null or not is_instance_valid(_jugador) or not _jugador.has_method("info_boost"):
		indicador_boost.visible = false
		return
	
	var info: Dictionary = _jugador.call("info_boost")
	if info.is_empty():
		indicador_boost.visible = false
		return
	
	var tipo: int = int(info["tipo"])
	var restante: float = float(info["restante"])
	indicador_boost.text = "%s · %ds" % [Boost.NOMBRES.get(tipo, "BONUS"), int(ceil(restante))]
	indicador_boost.add_theme_color_override("font_color", Boost.COLORES.get(tipo, Color.WHITE))
	indicador_boost.visible = true

#--- Progresion permanente ---

func _conectar_progresion() -> void:
	if _jugador == null:
		return
	if _jugador.has_signal("experiencia_cambiada"):
		_jugador.experiencia_cambiada.connect(_on_experiencia_cambiada)
	if _jugador.has_signal("subio_nivel"):
		_jugador.subio_nivel.connect(_on_subio_nivel)

func _actualizar_nivel() -> void:
	var nivel_actual := Progresion.nivel()
	var en_nivel := Progresion.xp_en_nivel()
	var siguiente := Progresion.xp_para_siguiente()
	
	if siguiente <= 0.0:
		#Nivel maximo: barra llena
		barra_xp.max_value = 1.0
		barra_xp.value = 1.0
		nivel_label.text = "NIVEL %d · MÁXIMO" % nivel_actual
	else:
		barra_xp.max_value = siguiente
		barra_xp.value = clampf(en_nivel, 0.0, siguiente)
		nivel_label.text = "NIVEL %d · %d/%d XP" % [nivel_actual, int(en_nivel), int(siguiente)]

func _on_experiencia_cambiada(_xp: float, _siguiente: float) -> void:
	_actualizar_nivel()

#Pulso del texto al subir de nivel
func _on_subio_nivel(_nivel_nuevo: int) -> void:
	_actualizar_nivel()
	nivel_label.pivot_offset = nivel_label.size * 0.5
	var tween := create_tween()
	tween.tween_property(nivel_label, "scale", Vector2(1.2, 1.2), 0.1)
	tween.parallel().tween_property(nivel_label, "modulate", Color(1.0, 0.85, 0.35), 0.1)
	tween.tween_property(nivel_label, "scale", Vector2.ONE, 0.35)
	tween.parallel().tween_property(nivel_label, "modulate", Color.WHITE, 0.35)

func _unhandled_input(evento: InputEvent) -> void:
	if get_viewport().is_input_handled():
		return
	if not _terminado:
		return
	
	#Cada pantalla final tiene sus propias opciones
	if nivel_completado.visible:
		_input_nivel_completado(evento)
	else:
		_input_game_over(evento)

func _input_game_over(evento: InputEvent) -> void:
	if evento.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		_reiniciar()
	
	if evento.is_action_pressed("salir"):
		get_viewport().set_input_as_handled()
		get_tree().paused = false
		get_tree().quit()

#ESPACIO: reiniciar, ESC: guardar y salir.
#ENTER no hace nada: "Siguiente nivel" es solo un indicador de lo que vendra
func _input_nivel_completado(evento: InputEvent) -> void:
	if evento.is_action_pressed("salir"):
		get_viewport().set_input_as_handled()
		_guardar_y_salir()
		return
	
	if not (evento is InputEventKey):
		return
	var tecla := evento as InputEventKey
	if not tecla.pressed or tecla.echo:
		return
	
	if tecla.physical_keycode == KEY_SPACE:
		get_viewport().set_input_as_handled()
		_reiniciar()

func _reiniciar() -> void:
	#Igual que en el menu de pausa: reiniciar descarta la partida guardada
	Guardado.borrar()
	get_tree().paused = false
	get_tree().reload_current_scene()

func _guardar_y_salir() -> void:
	var generador := get_node_or_null("../Nivel1/Generador")
	var contenedor := get_node_or_null("../Nivel1/Entidades")
	Guardado.guardar(_jugador, generador, contenedor, datos_guardado())
	get_tree().paused = false
	get_tree().quit()
