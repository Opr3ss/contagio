class_name Progresion
extends RefCounted

#Progresion permanente del jugador (experiencia y nivel).
#Vive en su propio archivo para que Guardado.borrar() (que se llama al morir,
#al reiniciar y en el game over) no la borre: el nivel sobrevive a la partida.

const NOMBRE_ARCHIVO := "perfil.save"
const VERSION := 1

#Curva: 100, 122, 149, 182... XP para pasar de nivel
const XP_BASE := 100.0
const CRECIMIENTO := 1.22
const NIVEL_MAXIMO := 20

#Cache en memoria: el archivo se lee una sola vez
static var _xp_total := 0.0
static var _cargado := false

static func _carpeta() -> String:
	return "user://savegames"

static func _ruta() -> String:
	return _carpeta().path_join(NOMBRE_ARCHIVO)

static func existe() -> bool:
	return FileAccess.file_exists(_ruta())

static func _asegurar_carpeta() -> void:
	var carpeta := _carpeta()
	if not DirAccess.dir_exists_absolute(carpeta):
		DirAccess.make_dir_recursive_absolute(carpeta)

#Costo de pasar del nivel n al n+1
static func xp_nivel(nivel: int) -> float:
	return XP_BASE * pow(CRECIMIENTO, maxi(nivel, 1) - 1)

#XP total acumulada (la unica cifra que se guarda en el perfil)
static func xp_total() -> float:
	_cargar_si_hace_falta()
	return _xp_total

#El nivel se deriva de la XP total: no se guarda para que no se desincronice
static func nivel() -> int:
	_cargar_si_hace_falta()
	var nivel_actual := 1
	var acumulada := 0.0
	while nivel_actual < NIVEL_MAXIMO and _xp_total >= acumulada + xp_nivel(nivel_actual):
		acumulada += xp_nivel(nivel_actual)
		nivel_actual += 1
	return nivel_actual

#XP dentro del nivel actual
static func xp_en_nivel() -> float:
	_cargar_si_hace_falta()
	var acumulada := 0.0
	for i in range(1, nivel()):
		acumulada += xp_nivel(i)
	return _xp_total - acumulada

#XP que falta para el siguiente nivel (0 si ya esta al maximo)
static func xp_para_siguiente() -> float:
	var nivel_actual := nivel()
	if nivel_actual >= NIVEL_MAXIMO:
		return 0.0
	return xp_nivel(nivel_actual)

#Suma XP, guarda en disco y devuelve el estado nuevo.
#subidas = cuantos niveles se han ganado con esta llamada
static func agregar_xp(cantidad: float) -> Dictionary:
	_cargar_si_hace_falta()
	var nivel_antes := nivel()
	_xp_total = maxf(_xp_total + maxf(cantidad, 0.0), 0.0)
	guardar()
	var nivel_despues := nivel()
	return {
		"nivel": nivel_despues,
		"subidas": maxi(nivel_despues - nivel_antes, 0),
		"xp": xp_en_nivel(),
		"siguiente": xp_para_siguiente(),
	}

static func guardar() -> bool:
	_asegurar_carpeta()
	var archivo := FileAccess.open(_ruta(), FileAccess.WRITE)
	if archivo == null:
		return false
	archivo.store_string(JSON.stringify({
		"version": VERSION,
		"xp_total": _xp_total,
	}))
	archivo.close()
	return true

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

static func _cargar_si_hace_falta() -> void:
	if _cargado:
		return
	_cargado = true
	_xp_total = 0.0
	var datos := leer()
	if datos.is_empty():
		return
	_xp_total = maxf(float(datos.get("xp_total", 0.0)), 0.0)

#Solo para un eventual boton de "borrar progreso"
static func borrar() -> void:
	_xp_total = 0.0
	_cargado = true
	if FileAccess.file_exists(_ruta()):
		DirAccess.remove_absolute(_ruta())
