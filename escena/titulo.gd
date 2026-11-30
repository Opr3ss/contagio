extends CanvasLayer

#Pantalla de titulo que aparece al iniciar la partida.
#Congela el juego (arbol pausado) mientras crece el titulo; se reanuda
#al pulsar una tecla de movimiento.

const ACCIONES_MOVIMIENTO := ["izquierda", "derecha", "arriba", "abajo"]

@onready var fondo: ColorRect = $Fondo
@onready var etiqueta: Label = $Centro/VBox/Etiqueta
@onready var objetivo: Label = $Centro/VBox/Objetivo
@onready var pista: Label = $Centro/VBox/Pista

var _tween: Tween = null
var _cerrando := false

func _ready() -> void:
	#Procesa siempre, incluso con el arbol pausado
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 20

	#Partida guardada en la pantalla de nivel completado: se vuelve directo
	#a esa pantalla (el HUD ya pausa el arbol) en vez de mostrar el titulo
	if Guardado.esta_completado():
		visible = false
		queue_free()
		return

	#Pivote centrado para que el escalado sea desde el centro.
	#Se usa el tamano minimo (basado en el texto) porque el layout
	#todavia no se ha calculado en _ready.
	etiqueta.pivot_offset = etiqueta.get_minimum_size() * 0.5

	#Congela el resto del juego
	get_tree().paused = true

	etiqueta.scale = Vector2(0.08, 0.08)
	etiqueta.modulate.a = 0.0
	objetivo.modulate.a = 0.0
	pista.modulate.a = 0.0
	
	_animar()

func _animar() -> void:
	_tween = create_tween()
	_tween.set_parallel(true)
	_tween.tween_property(etiqueta, "scale", Vector2.ONE, 3.0) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	#Los textos aparecen al mismo tiempo con el mismo efecto de fundido
	_tween.tween_property(etiqueta, "modulate:a", 1.0, 0.5)
	_tween.tween_property(objetivo, "modulate:a", 1.0, 0.5)
	_tween.tween_property(pista, "modulate:a", 1.0, 0.5)

func _unhandled_input(event: InputEvent) -> void:
	if _cerrando:
		return

	var es_movimiento := false
	for accion in ACCIONES_MOVIMIENTO:
		if event.is_action_pressed(accion):
			es_movimiento = true
			break

	if not es_movimiento:
		return

	get_viewport().set_input_as_handled()
	_cerrar()

func _cerrar() -> void:
	_cerrando = true
	if _tween != null and _tween.is_valid():
		_tween.kill()

	var t := create_tween()
	t.set_parallel(true)
	t.tween_property(etiqueta, "modulate:a", 0.0, 0.35)
	t.tween_property(objetivo, "modulate:a", 0.0, 0.35)
	t.tween_property(pista, "modulate:a", 0.0, 0.35)
	t.tween_property(fondo, "modulate:a", 0.0, 0.35)
	t.finished.connect(_finalizar)

func _finalizar() -> void:
	get_tree().paused = false

	var generador := get_parent().get_node_or_null("Nivel1/Generador")
	if generador != null and "tiempo_inicio" in generador:
		generador.tiempo_inicio = Time.get_ticks_msec()

	queue_free()
