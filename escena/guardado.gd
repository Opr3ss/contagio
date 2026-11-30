class_name Guardado
extends RefCounted

#Guardado/carga de la partida en un archivo local JSON

const NOMBRE_ARCHIVO := "partida.save"

static func _carpeta() -> String:
	#Se usa user:// para no mezclar datos de usuario con el proyecto ni con el ejecutable
	return "user://savegames"

static func _ruta() -> String:
	return _carpeta().path_join(NOMBRE_ARCHIVO)

static func existe() -> bool:
	return FileAccess.file_exists(_ruta())

static func borrar() -> void:
	if FileAccess.file_exists(_ruta()):
		DirAccess.remove_absolute(_ruta())

static func _asegurar_carpeta() -> void:
	var carpeta := _carpeta()
	if not DirAccess.dir_exists_absolute(carpeta):
		DirAccess.make_dir_recursive_absolute(carpeta)

#extras: datos que aporta quien guarda (cronometro, pantalla de nivel completado...)
static func guardar(jugador: Node, generador: Node, contenedor: Node, extras := {}) -> bool:
	_asegurar_carpeta()

	var datos := {}
	datos["version"] = 1
	for clave in extras:
		datos[clave] = extras[clave]

	#Tiempo y ritmo del spawner
	if generador != null:
		var inicio: int = generador.tiempo_inicio
		datos["tiempo_jugado"] = (Time.get_ticks_msec() - inicio) / 1000.0
		if generador.has_node("TemporizadorEnemigos"):
			datos["timer_enemigos_left"] = generador.get_node("TemporizadorEnemigos").time_left
		if generador.has_node("TemporizadorBoss"):
			datos["timer_boss_left"] = generador.get_node("TemporizadorBoss").time_left
		datos["boss_indice"] = generador.indice_boss

	#Jugador
	if jugador != null:
		var vida_jugador: Vida = jugador.get("vida") as Vida
		datos["jugador"] = {
			"posicion": [jugador.global_position.x, jugador.global_position.y],
			"vida": vida_jugador.actual if vida_jugador != null else 0,
			"vida_maxima": vida_jugador.maximo if vida_jugador != null else 0,
		}

	#Enemigos
	var lista: Array[Dictionary] = []
	if contenedor != null:
		for hijo in contenedor.get_children():
			if not (hijo is Enemigo):
				continue
			var enemigo := hijo as Enemigo
			if enemigo.vida == null or not enemigo.vida.esta_vivo():
				continue
			var frames_path := ""
			if enemigo.animated_sprite != null and enemigo.animated_sprite.sprite_frames != null:
				frames_path = enemigo.animated_sprite.sprite_frames.resource_path
			lista.append({
				"frames": frames_path,
				"posicion": [enemigo.global_position.x, enemigo.global_position.y],
				"escala": [enemigo.scale.x, enemigo.scale.y],
				"vida": enemigo.vida.actual,
				"vida_maxima": enemigo.vida.maximo,
				"dano": enemigo.dano,
				"intervalo_ataque": enemigo.intervalo_ataque,
			})
	datos["enemigos"] = lista

	var archivo := FileAccess.open(_ruta(), FileAccess.WRITE)
	if archivo == null:
		return false
	archivo.store_string(JSON.stringify(datos))
	archivo.close()
	return true

#Devuelve los datos del archivo de guardado, o {} si no existe o esta corrupto
static func leer() -> Dictionary:
	if not existe():
		return {}

	var archivo := FileAccess.open(_ruta(), FileAccess.READ)
	if archivo == null:
		return {}
	var texto := archivo.get_as_text()
	archivo.close()

	var json := JSON.new()
	if json.parse(texto) != OK:
		return {}
	if not (json.data is Dictionary):
		return {}
	return json.data

#True si la partida se guardo en la pantalla de nivel completado
static func esta_completado() -> bool:
	return bool(leer().get("nivel_completado", false))

static func cargar(jugador: Node, generador: Node, contenedor: Node) -> bool:
	var datos := leer()
	if datos.is_empty():
		return false

	#Tiempo y ritmo del spawner
	if generador != null and datos.has("tiempo_jugado"):
		var transcurrido: float = float(datos["tiempo_jugado"])
		generador.tiempo_inicio = Time.get_ticks_msec() - int(transcurrido * 1000.0)

		if generador.has_node("TemporizadorEnemigos"):
			var t1: Timer = generador.get_node("TemporizadorEnemigos")
			t1.stop()
			var left1: float = float(datos.get("timer_enemigos_left", 0.0))
			if left1 <= 0.0:
				left1 = generador.intervalo_actual() if generador.has_method("intervalo_actual") else 2.5
			t1.start(left1)

		if generador.has_node("TemporizadorBoss"):
			var t2: Timer = generador.get_node("TemporizadorBoss")
			t2.stop()
			if datos.has("boss_indice"):
				generador.indice_boss = int(datos["boss_indice"])
			var left2: float = float(datos.get("timer_boss_left", 0.0))
			if left2 <= 0.0:
				left2 = generador.espera_siguiente_boss()
			if left2 > 0.0:
				t2.start(left2)

	#Jugador
	if jugador != null and datos.has("jugador"):
		var jd: Dictionary = datos["jugador"]
		if jd.has("posicion"):
			var p: Array = jd["posicion"]
			jugador.global_position = Vector2(float(p[0]), float(p[1]))
		var vida_jugador: Vida = jugador.get("vida") as Vida
		if vida_jugador != null:
			if jd.has("vida_maxima"):
				vida_jugador.maximo = int(jd["vida_maxima"])
			if jd.has("vida"):
				vida_jugador.actual = int(jd["vida"])
			if vida_jugador.has_signal("cambio"):
				vida_jugador.cambio.emit(vida_jugador.actual, vida_jugador.maximo)

	#Enemigos: limpiar los existentes
	if contenedor != null:
		for hijo in contenedor.get_children():
			if hijo is Enemigo:
				hijo.queue_free()

		if datos.has("enemigos"):
			for entrada in datos["enemigos"]:
				var ed: Dictionary = entrada
				var frames_path: String = String(ed.get("frames", ""))
				if frames_path == "":
					continue
				var frames: SpriteFrames = ResourceLoader.load(frames_path) as SpriteFrames
				if frames == null:
					continue

				var escala := Vector2.ONE
				if ed.has("escala"):
					var s: Array = ed["escala"]
					escala = Vector2(float(s[0]), float(s[1]))

				var vida_max: int = int(ed.get("vida_maxima", 40))
				var dano: int = int(ed.get("dano", 5))

				var escena_enemigo := load("res://escena/enemigo.tscn") as PackedScene
				if escena_enemigo == null:
					continue
				var enemigo := escena_enemigo.instantiate() as Enemigo
				if enemigo == null:
					continue

				enemigo.configurar(frames, escala, vida_max, dano)
				if ed.has("posicion"):
					var pp: Array = ed["posicion"]
					enemigo.position = Vector2(float(pp[0]), float(pp[1]))
				if ed.has("intervalo_ataque"):
					enemigo.intervalo_ataque = float(ed["intervalo_ataque"])

				contenedor.add_child(enemigo, true)

				if enemigo.vida != null and ed.has("vida"):
					enemigo.vida.actual = int(ed["vida"])
					if enemigo.vida.has_signal("cambio"):
						enemigo.vida.cambio.emit(enemigo.vida.actual, enemigo.vida.maximo)

	return true
