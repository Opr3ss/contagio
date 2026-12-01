extends CanvasLayer

const ACCIONES_MOVIMIENTO := ["izquierda", "derecha", "arriba", "abajo"]

@onready var fondo: ColorRect = $Fondo
@onready var etiqueta: Label = $Centro/VBox/Etiqueta
@onready var objetivo: Label = $Centro/VBox/Objetivo
@onready var progreso: Label = $Centro/VBox/Progreso
@onready var pista: Label = $Centro/VBox/Pista

var _tween: Tween = null
var _cerrando := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 20

	if Guardado.esta_completado():
		visible = false
		queue_free()
		return

	etiqueta.pivot_offset = etiqueta.get_minimum_size() * 0.5

	progreso.text = _texto_progreso()

	get_tree().paused = true

	etiqueta.scale = Vector2(0.08, 0.08)
	etiqueta.modulate.a = 0.0
	objetivo.modulate.a = 0.0
	pista.modulate.a = 0.0
	
	_animar()

#Animacion entrada pantalla de título
func _animar() -> void:
	_tween = create_tween()
	_tween.set_parallel(true)
	_tween.tween_property(etiqueta, "scale", Vector2.ONE, 3.0) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_property(etiqueta, "modulate:a", 1.0, 0.5)
	_tween.tween_property(objetivo, "modulate:a", 1.0, 0.5)
	_tween.tween_property(progreso, "modulate:a", 1.0, 0.5)
	_tween.tween_property(pista, "modulate:a", 1.0, 0.5)

func _texto_progreso() -> String:
	var nivel_actual := Progresion.nivel()
	var siguiente := Progresion.xp_para_siguiente()
	if siguiente <= 0.0:
		return "NIVEL %d · MÁXIMO" % nivel_actual
	return "NIVEL %d · %d/%d XP" % [nivel_actual, int(Progresion.xp_en_nivel()), int(siguiente)]

func _unhandled_input(event: InputEvent) -> void:
	if _cerrando:
		return
		
#Tecla de movimiento para empezar
	var es_movimiento := false
	for accion in ACCIONES_MOVIMIENTO:
		if event.is_action_pressed(accion):
			es_movimiento = true
			break

	if not es_movimiento:
		return

	get_viewport().set_input_as_handled()
	_cerrar()

#Funcion salida del título
func _cerrar() -> void:
	_cerrando = true
	if _tween != null and _tween.is_valid():
		_tween.kill()

	var t := create_tween()
	t.set_parallel(true)
	t.tween_property(etiqueta, "modulate:a", 0.0, 0.35)
	t.tween_property(objetivo, "modulate:a", 0.0, 0.35)
	t.tween_property(progreso, "modulate:a", 0.0, 0.35)
	t.tween_property(pista, "modulate:a", 0.0, 0.35)
	t.tween_property(fondo, "modulate:a", 0.0, 0.35)
	t.finished.connect(_finalizar)

func _finalizar() -> void:
	get_tree().paused = false

	var generador := get_parent().get_node_or_null("Nivel1/Generador")
	if generador != null and "tiempo_inicio" in generador:
		generador.tiempo_inicio = Time.get_ticks_msec()

	queue_free()
