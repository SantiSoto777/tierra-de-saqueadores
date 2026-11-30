extends SceneTree
## Genera Castillo.tscn, Desierto.tscn y Exterior.tscn a partir de las
## ilustraciones de assets/maps/*.png.
##
## Cada mapa usa su imagen como suelo (Sprite2D escalado sin filtrado) y encima
## se construyen las colisiones, las salidas entre escenas, los puntos de
## aparicion, NPCs, enemigos y luces.
##
## Las colisiones se calculan sobre una rejilla en pixeles de la imagen original:
##   - "rects":  todo es solido salvo los rectangulos caminables declarados.
##   - "color_*": cada celda se clasifica por el color de sus pixeles (arena,
##                hierba, tierra...) y luego se aplican correcciones manuales.
## Las celdas solidas se fusionan en rectangulos (CollisionShape2D) dentro del
## StaticBody2D "Colisiones", editables desde el editor.
##
## Ejecutar:
##   Godot --headless --path <proyecto> --script res://tools/build_ref_maps.gd [-- <dir_debug>]
## Con <dir_debug> se guardan PNG con las colisiones pintadas en rojo.

const Kit = preload("res://tools/kenney_map_kit.gd")
const DOOR_SCRIPT: String = "res://scripts/scene_door.gd"
const CASTILLO: String = "res://scenes/Castillo.tscn"
const DESIERTO: String = "res://scenes/Desierto.tscn"
const EXTERIOR: String = "res://scenes/Exterior.tscn"
const MUNDO: String = "res://scenes/Mundo.tscn"

var _debug_dir: String = ""


func _init() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 0:
		_debug_dir = args[0]
	var only: String = args[1] if args.size() > 1 else ""
	for cfg in [_castillo(), _desierto(), _exterior()]:
		if only == "" or only == String(cfg["name"]):
			_build(cfg)
	quit()


# ====================================================================== mapas

static func R(x0: int, y0: int, x1: int, y1: int) -> Rect2:
	return Rect2(x0, y0, x1 - x0, y1 - y0)


static func P(pts: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in range(0, pts.size(), 2):
		out.append(Vector2(pts[i], pts[i + 1]))
	return out


func _castillo() -> Dictionary:
	var walk: Array = [
		R(65, 185, 572, 262),     # Celdas: pasillo de la prision (sala A)
		R(410, 255, 572, 300),
		R(545, 100, 572, 190),
		R(465, 290, 515, 380),    # Rastrillo oeste
		R(410, 365, 600, 425),    # Galeria oeste
		R(600, 140, 700, 300),    # Escalera norte
		R(595, 300, 700, 625),    # Pasillo central
		R(575, 615, 700, 712),
		R(700, 365, 897, 425),    # Galeria este
		R(795, 290, 845, 380),    # Rastrillo este
		R(725, 125, 1125, 295),   # Armeria (sala D)
		R(420, 445, 600, 620),    # Antesala oeste
		R(700, 445, 840, 684),    # Antesala este
		R(797, 680, 840, 800),    # Paso a la sala del ritual
		R(797, 800, 1210, 977),   # Sala del ritual
		R(507, 707, 772, 975),    # Vestibulo sur
		# Salas que en la ilustracion no tienen puerta: se abren pasos en el muro.
		R(220, 420, 388, 615),    # Sala de tortura (C)
		R(385, 520, 422, 575),    #   paso desde la antesala oeste
		R(40, 420, 140, 600),     # Despensa (B)
		R(138, 530, 222, 565),    #   paso desde la sala de tortura
		R(45, 800, 482, 985),     # Gran prision (I)
		R(478, 815, 512, 850),    #   paso desde el vestibulo sur
		R(45, 1060, 505, 1160),   # Cloaca (J)
		R(310, 980, 350, 1065),   #   paso desde la gran prision
		R(840, 445, 897, 520),    # Rincon junto a la antesala este
		R(925, 420, 1205, 520),   # Almacen (E)
		R(838, 482, 930, 515),    #   paso desde la antesala este
		R(1010, 515, 1065, 600),  #   rastrillo hacia el archivo
		R(862, 595, 1150, 700),   # Archivo (F)
		R(820, 1050, 1110, 1155), # Estudio (H)
		R(880, 970, 920, 1055),   #   paso desde la sala del ritual
	]
	var block: Array = [
		R(785, 140, 845, 186), R(920, 190, 1015, 246), R(1075, 125, 1125, 300),
		R(1012, 118, 1062, 164), R(725, 190, 776, 232),          # muebles armeria
		R(572, 782, 712, 895),                                   # foso con reja
		R(530, 850, 567, 922), R(715, 850, 752, 922),            # estatuas
		R(545, 752, 560, 798), R(724, 752, 739, 798),            # antorchas
		R(458, 472, 472, 508), R(818, 472, 832, 508),
		R(975, 845, 1075, 950),                                  # altar
		R(945, 785, 965, 850), R(1080, 785, 1100, 850),          # velas purpura
		R(857, 912, 877, 945), R(1165, 912, 1185, 945),
		R(852, 805, 905, 865), R(1172, 805, 1192, 865),          # columnas/barril
		# Sala de tortura y despensa.
		R(255, 525, 330, 575), R(365, 505, 395, 560), R(225, 515, 250, 590),
		R(225, 590, 275, 615), R(60, 500, 100, 560), R(90, 465, 135, 500),
		# Gran prision: jaulas, cama y mueble.
		R(48, 825, 82, 898), R(50, 915, 137, 975), R(452, 845, 475, 925),
		# Almacen y archivo.
		R(925, 420, 955, 450), R(930, 445, 975, 480), R(1005, 420, 1035, 445),
		R(1095, 420, 1125, 445), R(1145, 420, 1175, 445), R(1175, 435, 1205, 480),
		R(865, 595, 895, 625), R(905, 595, 940, 625), R(950, 595, 990, 625),
		R(1075, 600, 1130, 625), R(890, 665, 965, 700), R(1085, 625, 1140, 695),
		# Estudio.
		R(825, 1060, 875, 1140), R(982, 1050, 1020, 1085), R(1025, 1050, 1060, 1105),
		R(1070, 1065, 1105, 1155), R(907, 1097, 990, 1140),
	]
	var ops: Array = []
	for r in walk:
		ops.append(["walk", r])
	for r2 in block:
		ops.append(["block", r2])
	return {
		"name": "Castillo",
		"path": CASTILLO,
		"image": "res://assets/maps/castillo_mapa.png",
		"scale": 2,
		"cell": 5,
		"mode": "rects",
		"ops": ops,
		"modulate": Color(0.62, 0.58, 0.56, 1.0),
		"minimap_zoom": 0.16,
		"ground": {"saturation": 1.05, "contrast": 1.08, "tint": Vector3(1.0, 0.97, 0.93),
			"water_distort": 2.5, "water_flow": Vector2(0.012, 0.0),
			"water_tint": Vector3(0.8, 1.0, 0.95), "shimmer": 0.2, "sharpen": 0.5},
		"postfx": {"vignette": 0.6, "grain": 0.05, "bloom": 0.7, "bloom_threshold": 0.42,
			"fog_color": Color(0.05, 0.04, 0.09, 0.16)},
		"player_light": [0.55, 2.6, Color(1.0, 0.85, 0.65)],
		"ambient": ["motes"],
		"ambient_sounds": [["cave", -9.0]],
		"fx": [
			["sound", Vector2(270, 1110), "water", -6.0, 900.0],
			["sound", Vector2(650, 130), "fire", -15.0, 450.0],
			["sound", Vector2(640, 762), "fire", -15.0, 450.0],
			["sound", Vector2(645, 1115), "fire", -15.0, 450.0],
			["sound", Vector2(1020, 880), "fire", -18.0, 600.0],
		],
		"player": Vector2(648, 560),
		"spawns": {
			"DesdeExterior": Vector2(648, 920),
			"DesdeDesierto": Vector2(650, 268),
		},
		"script": "res://scripts/castle_quests.gd",
		"root_props": {"portal_position": Vector2(1020, 905), "mystic_position": Vector2(1120, 950)},
		"bonfires": [[Vector2(648, 590), true, "Brasero del castillo"]],
		"quests": ["res://data/quests/castillo_aldric.tres", "res://data/quests/castillo_bertrand.tres",
			"res://data/quests/castillo_cedric.tres", "res://data/quests/castillo_pipo.tres"],
		"doors": [
			{"name": "SalidaSur", "rect": R(590, 948, 705, 975), "target": EXTERIOR,
				"spawn": "DesdeCastillo", "label": "Salida - Aldea", "locked": true},
			{"name": "EscaleraNorte", "rect": R(612, 140, 688, 172), "target": DESIERTO,
				"spawn": "DesdeCastillo", "label": "Escalera - Desierto", "locked": true},
		],
		"npcs": [
			["Pipo", "Pipo el bufon", Vector2(650, 430), "Peasant_P1.PNG", 0,
				"Jiji! Bienvenido al castillo, aventurero. Cuatro almas necesitan ayuda aqui...",
				{"lpc_skin": "res://assets/lpc/skins/bufon.png", "lpc_pose": "dance",
					"quest": "res://data/quests/castillo_pipo.tres",
					"active_text": "Mis cascabeles! Sin ellos el rey no se rie. Busca en la despensa, el archivo y el estudio.",
					"completed_text": "Tilin tilin! Toma esta antorcha, te alumbrara en la oscuridad."}],
			["SirAldric", "Sir Aldric", Vector2(300, 235), "Human_P1.png", 0,
				"Los esqueletos me vencieron...",
				{"lpc_skin": "res://assets/lpc/skins/caballero_herido.png", "lpc_pose": "sit",
					"quest": "res://data/quests/castillo_aldric.tres",
					"active_text": "Los esqueletos rondan las galerias y la armeria. Acaba con ellos.",
					"completed_text": "Mi honor esta a salvo. Lleva mi escudo, te protegera."}],
			["SirBertrand", "Sir Bertrand", Vector2(180, 880), "Human_P1.png", 0,
				"Mi espada... la perdi en la cloaca...",
				{"lpc_skin": "res://assets/lpc/skins/caballero_caido.png", "lpc_pose": "hurt",
					"quest": "res://data/quests/castillo_bertrand.tres",
					"active_text": "La cloaca esta bajo esta prision, al sur. Mi espada brilla, la veras.",
					"completed_text": "Quedatela, yo ya no puedo empunarla. Y toma esta pocion."}],
			["SirCedric", "Sir Cedric", Vector2(760, 560), "Human_P1.png", 0,
				"El carcelero me humillo ante todos...",
				{"lpc_skin": "res://assets/lpc/skins/caballero_veterano.png", "lpc_pose": "idle",
					"quest": "res://data/quests/castillo_cedric.tres",
					"active_text": "El carcelero vigila la gran prision, al oeste. Derrotalo.",
					"completed_text": "Gracias. Este baculo te hara mas veloz."}],
		],
		"enemies": [
			["Esqueleto1", "Esqueleto", "skeleton", Vector2(790, 400), "Raver_PN.png", Color(1, 1, 1, 1),
				{"lpc_skin": "res://assets/lpc/skins/esqueleto.png", "max_health": 50, "damage": 6}],
			["Esqueleto2", "Esqueleto", "skeleton", Vector2(1000, 250), "Raver_PN.png", Color(1, 1, 1, 1),
				{"lpc_skin": "res://assets/lpc/skins/esqueleto.png", "max_health": 50, "damage": 6}],
			["Esqueleto3", "Esqueleto", "skeleton", Vector2(1050, 470), "Raver_PN.png", Color(1, 1, 1, 1),
				{"lpc_skin": "res://assets/lpc/skins/esqueleto.png", "max_health": 50, "damage": 6}],
			["GuardiaCorrupto", "Guardia corrupto", "guard", Vector2(950, 650), "Warrior_P1.png",
				Color(1, 1, 1, 1), {"lpc_skin": "res://assets/lpc/skins/guardia_oscuro.png", "max_health": 80}],
			["Carcelero", "Carcelero", "jailer", Vector2(340, 930), "Modern_Hoodlum_P1.png",
				Color(1, 1, 1, 1), {"lpc_skin": "res://assets/lpc/skins/carcelero.png",
					"max_health": 110, "damage": 9}],
			["Torturador", "Torturador", "torturer", Vector2(300, 480), "Warrior_P1.png",
				Color(1, 1, 1, 1), {"lpc_skin": "res://assets/lpc/skins/verdugo.png", "max_health": 80}],
			["RataGigante", "Rata gigante", "rat", Vector2(250, 1072), "Raver_P0.png", Color(1, 1, 1, 1),
				{"lpc_skin": "res://assets/animales/skins/rata.png", "max_health": 40}],
			["CapitanCastillo", "Hechicero del ritual", "captain", Vector2(900, 900), "Warrior_P2.png",
				Color(1, 1, 1, 1), {"lpc_skin": "res://assets/lpc/skins/hechicero.png", "max_health": 100}],
		],
		"items": [
			["EspadaCaballero", "Espada del caballero", "espada_caballero", "espada_caballero", Vector2(420, 1120)],
			["Cascabel1", "Cascabel", "cascabel", "cascabel", Vector2(70, 440)],
			["Cascabel2", "Cascabel", "cascabel", "cascabel", Vector2(1010, 660)],
			["Cascabel3", "Cascabel", "cascabel", "cascabel", Vector2(1000, 1145)],
			["Pocion1", "Pocion de vida", "pocion", "pocion", Vector2(650, 250)],
			["Agua1", "Agua bendita", "agua", "agua", Vector2(620, 700)],
		],
		"lights": [
			[Vector2(80, 155), 0], [Vector2(315, 150), 0], [Vector2(240, 135), 0],
			[Vector2(360, 135), 0], [Vector2(470, 135), 0],
			[Vector2(605, 130), 0], [Vector2(688, 130), 0], [Vector2(875, 90), 0],
			[Vector2(1055, 380), 0], [Vector2(465, 485), 0], [Vector2(825, 485), 0],
			[Vector2(552, 762), 0], [Vector2(730, 762), 0], [Vector2(1130, 640), 0],
			[Vector2(562, 1115), 0], [Vector2(728, 1115), 0], [Vector2(135, 760), 0],
			[Vector2(390, 755), 0], [Vector2(240, 430), 0], [Vector2(368, 430), 0],
			[Vector2(125, 405), 0], [Vector2(1010, 1060), 0], [Vector2(970, 1105), 0],
			[Vector2(953, 795), 1], [Vector2(1090, 795), 1], [Vector2(865, 925), 1],
			[Vector2(1175, 925), 1], [Vector2(1020, 880), 1],
		],
	}


func _desierto() -> Dictionary:
	var ops: Array = [
		# Montanas del sur y macizo de la mina (sureste).
		["block", P([0, 985, 120, 975, 240, 992, 330, 1000, 450, 990, 560, 1000,
			700, 985, 790, 990, 850, 930, 900, 878, 940, 880, 1000, 835, 1010, 800,
			1100, 790, 1200, 800, 1300, 790, 1402, 770, 1402, 1122, 0, 1122])],
		# Meseta de arena sobre la mina: se sube desde el desierto y la boca
		# de la mina queda justo debajo.
		["walk", P([1005, 795, 1060, 788, 1140, 795, 1150, 880, 1128, 905,
			1078, 905, 1015, 872])],
		["walk", R(1080, 880, 1124, 975)],
		# Oasis oeste: solo se camina por la hierba (agua, troncos y acantilados no).
		["grass", P([0, 500, 90, 495, 200, 520, 275, 560, 300, 640, 320, 700, 300, 790,
			270, 860, 260, 960, 230, 1000, 0, 1000])],
		["walk", R(205, 790, 270, 825)],   # puente sobre la cascada
		["walk", R(215, 955, 268, 990)],   # puente sur
		# Ciudad: murallas y casas solidas, avenida central y puertas abiertas.
		["block", R(75, 55, 455, 345)],
		["walk", R(248, 80, 284, 345)],
		["walk", R(160, 195, 380, 215)],
		["walk", R(248, 345, 282, 505)],   # camino y escalera de la meseta
		# Escaleras de las mesetas del este.
		["walk", R(1210, 215, 1250, 275)],
		["walk", R(1270, 585, 1310, 635)],
		# Cueva del norte.
		["walk", R(838, 170, 882, 252)],
	]
	return {
		"name": "Desierto",
		"path": DESIERTO,
		"image": "res://assets/maps/desierto_mapa.png",
		"scale": 3,
		"cell": 6,
		"mode": "color_desert",
		"ops": ops,
		"modulate": Color(1, 1, 1, 1),
		"minimap_zoom": 0.08,
		"ground": {"saturation": 1.1, "contrast": 1.06, "tint": Vector3(1.03, 1.0, 0.94),
			"cloud_strength": 0.12, "water_flow": Vector2(0.01, 0.03), "shimmer": 0.4,
			"water_distort": 3.0, "fall_speed": 1.1},
		"postfx": {"heat": 1.0, "vignette": 0.28, "vignette_color": Vector3(0.35, 0.2, 0.05),
			"grain": 0.025, "bloom": 0.35, "bloom_threshold": 0.72},
		"ambient": ["sand", "dust"],
		"ambient_sounds": [["wind", -11.0]],
		"fx": [
			["fire", Vector2(544, 890)],
			["smoke", Vector2(544, 884)],
			["light", Vector2(544, 888), Color(1, 0.65, 0.3), 0.35, 1.3],
			["sound", Vector2(544, 890), "fire", -10.0, 700.0],
			["sound", Vector2(175, 745), "waterfall", -5.0, 1300.0],
			["sound", Vector2(232, 742), "waterfall", -7.0, 1300.0],
			["sound", Vector2(110, 600), "water", -9.0, 900.0],
			["sound", Vector2(735, 315), "water", -12.0, 700.0],
		],
		"player": Vector2(80, 468),
		"script": "res://scripts/castle_quests.gd",
		"root_props": {"portal_position": Vector2(1300, 505), "mystic_position": Vector2(1185, 505),
			"next_scene": MUNDO, "next_spawn": "DesdeDesierto", "portal_flag": "portal_desierto",
			"portal_color": Color(1.0, 0.45, 0.1),
			"mystic_greeting": "El desierto te ha puesto a prueba y has vencido...\nEl portal del obelisco lleva a la guarida del dragon de dos cabezas, en lo mas hondo de la mazmorra. Descansa en la hoguera antes de cruzarlo.",
			"mystic_announce": "Las seis pruebas del desierto estan cumplidas...\nUn portal de fuego se ha abierto junto al obelisco, al este."},
		"spawns": {
			"DesdeExterior": Vector2(42, 468),
			"DesdeCastillo": Vector2(860, 238),
			"DesdeMazmorra": Vector2(1240, 560),
		},
		"doors": [
			{"name": "SenderoOeste", "rect": R(0, 445, 14, 492), "target": EXTERIOR,
				"spawn": "DesdeDesierto", "label": "Aldea"},
			{"name": "Cueva", "rect": R(840, 168, 880, 192), "target": CASTILLO,
				"spawn": "DesdeDesierto", "label": "Cueva - Castillo"},
		],
		"bonfires": [[Vector2(544, 892), false, "Hoguera del campamento"],
			[Vector2(300, 470), true, "Hoguera de la ciudad"],
			[Vector2(1225, 585), true, "Hoguera del obelisco"]],
		"quests": ["res://data/quests/des_agua.tres", "res://data/quests/des_escorpiones.tres",
			"res://data/quests/des_bandidos.tres", "res://data/quests/des_ambar.tres",
			"res://data/quests/des_tablillas.tres", "res://data/quests/des_faraon.tres"],
		"npcs": [
			["Mercader", "Mercader de la ciudad", Vector2(265, 230), "Peasant_P1.PNG", 0,
				"Bienvenido a la ciudad de las cupulas.",
				{"lpc_skin": "res://assets/lpc/skins/mercader_desierto.png", "quest": "res://data/quests/des_agua.tres",
					"active_text": "Sin agua la ciudad morira. Busca los odres en el oasis del oeste.",
					"completed_text": "Agua fresca! Que el oasis te proteja con su amuleto."}],
			["Capitana", "Capitana de la guardia", Vector2(300, 520), "Human_P1.png", 64,
				"Vigilo la escalera de la meseta.",
				{"lpc_skin": "res://assets/lpc/skins/guardia_pueblo.png", "quest": "res://data/quests/des_bandidos.tres",
					"active_text": "Los saqueadores acampan al este, al pie del obelisco. Su jefe es el mas peligroso.",
					"completed_text": "La banda ha caido. Este anillo es tuyo, te lo has ganado."}],
			["Nomada", "Nomada", Vector2(545, 925), "Human_P1.png", 64,
				"Nuestro campamento viaja con las dunas.",
				{"lpc_skin": "res://assets/lpc/skins/nomada.png", "quest": "res://data/quests/des_escorpiones.tres",
					"active_text": "Los escorpiones rondan las dunas del centro. Su veneno quema, ve con cuidado.",
					"completed_text": "Las caravanas te lo agradecen. Las escamas del amuleto frenan el veneno."}],
			["Minero", "Minero", Vector2(1065, 830), "Human_P1.png", 64,
				"La mina esta cerrada desde que desperto la bestia.",
				{"lpc_skin": "res://assets/lpc/skins/herrero.png", "quest": "res://data/quests/des_ambar.tres",
					"active_text": "Con un pico puedes sacar ambar de las rocas doradas de esta meseta.",
					"completed_text": "Ambar puro! Toma este anillo, el viento te llevara mas rapido."}],
			["Sabio", "Sabio del obelisco", Vector2(1230, 520), "Hero_P1.png", 192,
				"El obelisco marca el camino a las ruinas del templo, al norte.",
				{"lpc_skin": "res://assets/lpc/skins/sabio.png", "quest": "res://data/quests/des_tablillas.tres",
					"active_text": "Las tablillas cuentan como abrir el portal del obelisco. Traemelas.",
					"completed_text": "Las tablillas hablan de un dragon de dos cabezas: fuego y veneno. Este amuleto te protegera del fuego."}],
			["Sacerdotisa", "Sacerdotisa del templo", Vector2(1230, 290), "Hero_P1.png", 192,
				"Este templo esta maldito.",
				{"lpc_skin": "res://assets/lpc/skins/sabia.png", "quest": "res://data/quests/des_faraon.tres",
					"active_text": "Las momias y el faraon vagan por las ruinas, arriba. Destruyelos.",
					"completed_text": "La maldicion se ha roto. Lleva el amuleto del faraon, te hara mas fuerte."}],
		],
		"items": [
			["Odre1", "Odre de agua", "odre", "odre", Vector2(70, 560)],
			["Odre2", "Odre de agua", "odre", "odre", Vector2(250, 600)],
			["Odre3", "Odre de agua", "odre", "odre", Vector2(160, 880)],
			["Odre4", "Odre de agua", "odre", "odre", Vector2(40, 950)],
			["Tablilla1", "Tablilla antigua", "tablilla", "tablilla", Vector2(905, 245)],
			["Tablilla2", "Tablilla antigua", "tablilla", "tablilla", Vector2(905, 690)],
			["Tablilla3", "Tablilla antigua", "tablilla", "tablilla", Vector2(1255, 175)],
			["Elixir1", "Elixir del desierto", "elixir", "elixir", Vector2(735, 380)],
			["Pocion1", "Pocion de vida", "pocion", "pocion", Vector2(1160, 640)],
		],
		"rocks": [[Vector2(1030, 815), "ambar"], [Vector2(1120, 812), "ambar"], [Vector2(1095, 865), "ambar"],
			[Vector2(1040, 868), "ambar"], [Vector2(1135, 860), "ambar"], [Vector2(1075, 905), "ambar"]],
		"enemies": [
			["Escorpion", "Escorpion", "scorpion", Vector2(700, 600), "Raver_P0.png", Color(1, 1, 1, 1),
				{"lpc_skin": "res://assets/animales/skins/escorpion.png", "max_health": 60, "damage": 8, "respawn_time": 45.0}],
			["Escorpion2", "Escorpion", "scorpion", Vector2(820, 520), "Raver_P0.png", Color(1, 1, 1, 1),
				{"lpc_skin": "res://assets/animales/skins/escorpion.png", "max_health": 60, "damage": 8, "respawn_time": 45.0}],
			["Escorpion3", "Escorpion", "scorpion", Vector2(600, 720), "Raver_P0.png", Color(1, 1, 1, 1),
				{"lpc_skin": "res://assets/animales/skins/escorpion.png", "max_health": 60, "damage": 8, "respawn_time": 45.0}],
			["Escorpion4", "Escorpion", "scorpion", Vector2(950, 560), "Raver_P0.png", Color(1, 1, 1, 1),
				{"lpc_skin": "res://assets/animales/skins/escorpion.png", "max_health": 60, "damage": 8, "respawn_time": 45.0}],
			["Escorpion5", "Escorpion", "scorpion", Vector2(760, 430), "Raver_P0.png", Color(1, 1, 1, 1),
				{"lpc_skin": "res://assets/animales/skins/escorpion.png", "max_health": 60, "damage": 8, "respawn_time": 45.0}],
			["Bandido", "Saqueador", "bandit", Vector2(1000, 650), "Modern_Hoodlum_P1.png", Color(1, 1, 1, 1),
				{"lpc_skin": "res://assets/lpc/skins/bandido_desierto.png", "max_health": 90, "damage": 9}],
			["Bandido2", "Saqueador", "bandit", Vector2(1080, 700), "Modern_Hoodlum_P1.png", Color(1, 1, 1, 1),
				{"lpc_skin": "res://assets/lpc/skins/bandido_desierto.png", "max_health": 90, "damage": 9}],
			["Bandido3", "Saqueador", "bandit", Vector2(940, 610), "Modern_Hoodlum_P1.png", Color(1, 1, 1, 1),
				{"lpc_skin": "res://assets/lpc/skins/bandido_desierto.png", "max_health": 90, "damage": 9}],
			["JefeBandido", "Jefe saqueador", "bandit", Vector2(1060, 615), "Modern_Hoodlum_P1.png", Color(1, 0.8, 0.75, 1),
				{"lpc_skin": "res://assets/lpc/skins/bandido.png", "max_health": 220, "damage": 13,
					"drops": {"pocion": Vector2i(1, 1)}}],
			["Momia", "Momia", "mummy", Vector2(1200, 195), "Raver_PN.png", Color(1, 1, 1, 1),
				{"lpc_skin": "res://assets/lpc/skins/momia.png", "max_health": 120, "damage": 10}],
			["Momia2", "Momia", "mummy", Vector2(1290, 165), "Raver_PN.png", Color(1, 1, 1, 1),
				{"lpc_skin": "res://assets/lpc/skins/momia.png", "max_health": 120, "damage": 10}],
			["Faraon", "Momia faraon", "mummy", Vector2(1245, 135), "Raver_PN.png", Color(1.25, 1.1, 0.6, 1),
				{"lpc_skin": "res://assets/lpc/skins/momia.png", "max_health": 260, "damage": 14,
					"drops": {"elixir": Vector2i(1, 1)}}],
		],		"lights": [],
	}


func _exterior() -> Dictionary:
	var walk: Array = [
		R(245, 300, 950, 570),     # interior de la aldea (plaza y patios)
		R(135, 280, 215, 640),     # anillo oeste
		R(200, 230, 290, 300), R(230, 205, 330, 265), R(320, 165, 420, 225),
		R(400, 125, 490, 180), R(440, 0, 500, 140),   # camino norte
		R(480, 125, 830, 168), R(780, 95, 850, 165),  # camino a la cueva
		R(820, 150, 905, 240), R(850, 230, 925, 445), # bajada este
		R(150, 600, 960, 665),     # anillo sur
		R(455, 560, 525, 615), R(705, 560, 775, 615), # puertas sur de la valla
		R(940, 405, 1120, 470), R(1090, 360, 1170, 405), R(1110, 395, 1180, 440),
		R(1165, 180, 1345, 420),   # claro del bosque
	]
	var block: Array = [
		R(285, 250, 445, 395), R(445, 330, 500, 392),  # herreria y armeria
		R(295, 378, 355, 425),                          # yunque
		R(528, 255, 648, 385), R(530, 368, 582, 396),   # tienda
		R(670, 352, 720, 415), R(705, 258, 820, 385), R(805, 345, 838, 415),
		R(285, 450, 455, 560),                          # huerto vallado
		R(530, 455, 690, 565),                          # puesto de comida
		R(775, 470, 925, 575),                          # pozos
		R(228, 300, 248, 600),                          # valla oeste
		R(230, 570, 455, 605), R(525, 570, 705, 605), R(775, 570, 960, 605),
		R(940, 475, 975, 600),                          # valla este
		R(1060, 200, 1195, 280),                        # estanque
		R(1222, 295, 1262, 335),                        # fogata
		R(1195, 240, 1280, 275),                        # muro de piedra
		R(840, 95, 960, 190),                           # rocas de la cueva
		# Objetos de la plaza.
		R(418, 390, 482, 416),                          # mesa de hierbas
		R(508, 388, 548, 416),                          # pociones del suelo
		R(650, 345, 668, 418), R(898, 262, 914, 334),   # farolas
		R(842, 432, 856, 505), R(530, 478, 545, 552), R(276, 360, 288, 420),
		R(252, 360, 272, 472),                          # postes del cobertizo
	]
	var ops: Array = []
	for r in walk:
		ops.append(["walk", r])
	for r2 in block:
		ops.append(["block", r2])
	return {
		"name": "Exterior",
		"path": EXTERIOR,
		"image": "res://assets/maps/exterior_mapa.png",
		"scale": 2,
		"cell": 4,
		"mode": "rects",
		"ops": ops,
		"modulate": Color(1, 0.99, 0.95, 1),
		"minimap_zoom": 0.14,
		"ground": {"water_flow": Vector2(0.02, 0.02)},
		"postfx": {"vignette": 0.3, "vignette_color": Vector3(0.02, 0.06, 0.02),
			"grain": 0.02, "bloom": 0.35, "bloom_threshold": 0.68},
		"ambient": ["leaves", "pollen"],
		"ambient_sounds": [["wind", -19.0], ["birds", -11.0]],
		"lights": [[Vector2(780, 95), 0]],
		"fx": [
			["smoke", Vector2(422, 282)],
			["smoke", Vector2(790, 268)],
			["fire", Vector2(392, 382)],
			["light", Vector2(392, 380), Color(1, 0.6, 0.25), 0.7, 1.4],
			["sound", Vector2(392, 380), "fire", -10.0, 600.0],
			["fire", Vector2(1240, 318)],
			["smoke", Vector2(1240, 312)],
			["light", Vector2(1240, 315), Color(1, 0.65, 0.3), 0.6, 1.6],
			["sound", Vector2(1240, 315), "fire", -10.0, 500.0],
			["fire", Vector2(1252, 522)],
			["light", Vector2(1252, 520), Color(1, 0.65, 0.3), 0.6, 1.6],
			["light", Vector2(660, 352), Color(1, 0.85, 0.55), 0.45, 0.9],
			["light", Vector2(905, 275), Color(1, 0.85, 0.55), 0.45, 0.9],
			["light", Vector2(850, 440), Color(1, 0.85, 0.55), 0.45, 0.9],
			["light", Vector2(538, 488), Color(1, 0.85, 0.55), 0.45, 0.9],
			["sound", Vector2(1130, 240), "water", -12.0, 500.0],
			["sound", Vector2(1150, 640), "water", -6.0, 900.0],
		],
		"player": Vector2(600, 430),
		"spawns": {
			"DesdeCastillo": Vector2(815, 140),
			"DesdeDesierto": Vector2(468, 30),
		},
		"doors": [
			{"name": "Cueva", "rect": R(800, 92, 834, 112), "target": CASTILLO,
				"spawn": "DesdeExterior", "label": "Cueva - Castillo"},
			{"name": "CaminoNorte", "rect": R(440, 0, 498, 12), "target": DESIERTO,
				"spawn": "DesdeExterior", "label": "Desierto"},
		],
		"npcs": [
			["Herrero", "Herrero", Vector2(398, 418), "Human_P1.png", 64,
				"Si necesitas una espada mejor, vuelve cuando tengas lingotes.",
				{"lpc_skin": "res://assets/lpc/skins/herrero.png", "role": "smith"}],
			["Tendero", "Tendero", Vector2(600, 396), "Peasant_P1.PNG", 0,
				"Pociones frescas. La cueva del norte lleva al castillo.",
				{"lpc_skin": "res://assets/lpc/skins/tendero.png", "quest": "res://data/quests/aldea_tendero.tres",
					"active_text": "Los lobos rondan el claro del este, pasando el puente.",
					"completed_text": "Gracias! Ahora los viajeros pueden pasar tranquilos."}],
			["Cocinera", "Cocinera", Vector2(612, 448), "Hero_P1.png", 192,
				"La comida de hoy: guiso de jabali.",
				{"lpc_skin": "res://assets/lpc/skins/cocinera.png", "role": "cook",
					"quest": "res://data/quests/aldea_cocinera.tres",
					"completed_text": "Que guiso tan rico! Tu carne siempre es bienvenida."}],
			["GuardiaPueblo", "Guardia del pueblo", Vector2(452, 150), "Human_P1.png", 128,
				"Vigilo el camino del norte.",
				{"lpc_skin": "res://assets/lpc/skins/guardia_pueblo.png", "quest": "res://data/quests/aldea_guardia.tres",
					"active_text": "El bandido se esconde en el camino de la cueva, al noreste.",
					"completed_text": "Buen trabajo. El camino vuelve a ser seguro."}],
		],
		"quests": ["res://data/quests/aldea_cocinera.tres", "res://data/quests/aldea_tendero.tres",
			"res://data/quests/aldea_guardia.tres"],
		"bonfires": [[Vector2(1240, 318), false, "Hoguera del claro"]],
		"rocks": [Vector2(160, 290), Vector2(190, 570), Vector2(330, 612), Vector2(520, 150),
			Vector2(760, 140), Vector2(908, 300), Vector2(1185, 205), Vector2(1325, 395)],
		"forge": Vector2(318, 440),
		"enemies": [
			["Lobo", "Lobo", "wolf", Vector2(1270, 230), "Raver_P0.png", Color(1, 1, 1, 1),
				{"lpc_skin": "res://assets/animales/skins/lobo.png", "max_health": 60, "respawn_time": 60.0, "speed": 80.0}],
			["Lobo2", "Lobo", "wolf", Vector2(1230, 380), "Raver_P0.png", Color(1, 1, 1, 1),
				{"lpc_skin": "res://assets/animales/skins/lobo.png", "max_health": 60, "respawn_time": 60.0, "speed": 80.0}],
			["Jabali", "Jabali", "boar", Vector2(175, 500), "Raver_PN.png", Color(1, 1, 1, 1),
				{"lpc_skin": "res://assets/animales/skins/jabali.png", "max_health": 45, "damage": 5,
					"drops": {"carne_cruda": Vector2i(1, 3)}, "respawn_time": 40.0}],
			["Jabali2", "Jabali", "boar", Vector2(175, 330), "Raver_PN.png", Color(1, 1, 1, 1),
				{"lpc_skin": "res://assets/animales/skins/jabali.png", "max_health": 45, "damage": 5,
					"drops": {"carne_cruda": Vector2i(1, 3)}, "respawn_time": 40.0}],
			["Jabali3", "Jabali", "boar", Vector2(450, 640), "Raver_PN.png", Color(1, 1, 1, 1),
				{"lpc_skin": "res://assets/animales/skins/jabali.png", "max_health": 45, "damage": 5,
					"drops": {"carne_cruda": Vector2i(1, 3)}, "respawn_time": 40.0}],
			["Jabali4", "Jabali", "boar", Vector2(850, 640), "Raver_PN.png", Color(1, 1, 1, 1),
				{"lpc_skin": "res://assets/animales/skins/jabali.png", "max_health": 45, "damage": 5,
					"drops": {"carne_cruda": Vector2i(1, 3)}, "respawn_time": 40.0}],
			["Bandido", "Bandido", "bandit", Vector2(680, 148), "Modern_Hoodlum_P1.png", Color(1, 1, 1, 1),
				{"lpc_skin": "res://assets/lpc/skins/bandido.png", "max_health": 90}],
		],
	}

# ============================================================ clasificacion

func _is_sand(c: Color) -> bool:
	return c.h >= 0.07 and c.h <= 0.17 and c.s >= 0.22 and c.s <= 0.80 and c.v >= 0.72


func _is_village_ground(c: Color) -> bool:
	# Hierba
	if c.h >= 0.17 and c.h <= 0.36 and c.s >= 0.35 and c.v >= 0.36:
		return true
	# Tierra / camino
	if c.h >= 0.04 and c.h <= 0.14 and c.s >= 0.22 and c.s <= 0.72 and c.v >= 0.42:
		return true
	# Losas grises del camino
	if c.s <= 0.18 and c.v >= 0.48 and c.v <= 0.86:
		return true
	return false


func _classify(cfg: Dictionary, img: Image, gw: int, gh: int) -> PackedByteArray:
	var cell: int = int(cfg["cell"])
	var mode: String = String(cfg["mode"])
	var blocked := PackedByteArray()
	blocked.resize(gw * gh)
	blocked.fill(1)
	if mode == "rects":
		return blocked
	if mode == "open":
		blocked.fill(0)
		return blocked
	var w: int = img.get_width()
	var h: int = img.get_height()
	for gy in range(gh):
		for gx in range(gw):
			var good: int = 0
			var dark: int = 0
			var total: int = 0
			for py in range(gy * cell, mini((gy + 1) * cell, h)):
				for px in range(gx * cell, mini((gx + 1) * cell, w)):
					var c: Color = img.get_pixel(px, py)
					total += 1
					if c.v < 0.22:
						dark += 1
					if mode == "color_desert":
						if _is_sand(c):
							good += 1
					elif _is_village_ground(c):
						good += 1
			if total == 0:
				continue
			var ratio: float = float(good) / float(total)
			var dark_ratio: float = float(dark) / float(total)
			var ok: bool = ratio >= 0.72
			if mode == "color_village":
				ok = ratio >= 0.70 and dark_ratio < 0.10
			blocked[gy * gw + gx] = 0 if ok else 1
	return blocked


func _apply_ops(cfg: Dictionary, blocked: PackedByteArray, gw: int, gh: int) -> void:
	var cell: int = int(cfg["cell"])
	for op in cfg["ops"]:
		var kind: String = String(op[0])
		var value: int = 0 if kind == "walk" else 1
		var shape: Variant = op[1]
		var bounds: Rect2
		if shape is Rect2:
			bounds = shape
		else:
			var poly: PackedVector2Array = shape
			bounds = Rect2(poly[0], Vector2.ZERO)
			for p in poly:
				bounds = bounds.expand(p)
		var gx0: int = maxi(0, int(floor(bounds.position.x / cell)))
		var gy0: int = maxi(0, int(floor(bounds.position.y / cell)))
		var gx1: int = mini(gw - 1, int(ceil(bounds.end.x / cell)))
		var gy1: int = mini(gh - 1, int(ceil(bounds.end.y / cell)))
		for gy in range(gy0, gy1 + 1):
			for gx in range(gx0, gx1 + 1):
				var center := Vector2((gx + 0.5) * cell, (gy + 0.5) * cell)
				var inside: bool = false
				if shape is Rect2:
					inside = (shape as Rect2).has_point(center)
				else:
					inside = Geometry2D.is_point_in_polygon(center, shape)
				if inside:
					# "grass": dentro de la zona, solo es caminable la hierba.
					if kind == "grass":
						blocked[gy * gw + gx] = 0 if _is_grass_cell(gx, gy, cell) else 1
					else:
						blocked[gy * gw + gx] = value


var _op_img: Image = null
var _op_water: Image = null


## Celda con hierba (ni agua, ni troncos, ni sombras de arboles).
func _is_grass_cell(gx: int, gy: int, cell: int) -> bool:
	if _op_img == null:
		return false
	var good: int = 0
	var dark: int = 0
	var total: int = 0
	for py in range(gy * cell, mini((gy + 1) * cell, _op_img.get_height())):
		for px in range(gx * cell, mini((gx + 1) * cell, _op_img.get_width())):
			total += 1
			if _op_water != null:
				var m: Color = _op_water.get_pixel(px, py)
				if m.r > 0.5 or m.g > 0.5:
					return false
			var c: Color = _op_img.get_pixel(px, py)
			if c.v < 0.3:
				dark += 1
			if (c.h >= 0.15 and c.h <= 0.38 and c.s >= 0.3 and c.v >= 0.35) or _is_sand(c):
				good += 1
	return total > 0 and float(good) / total >= 0.6 and float(dark) / total < 0.15


## Elimina islas caminables muy pequenas (ruido de color) y huecos solidos
## diminutos en zonas abiertas.
func _clean(blocked: PackedByteArray, gw: int, gh: int, min_walk: int) -> void:
	var seen := PackedByteArray()
	seen.resize(gw * gh)
	for start in range(gw * gh):
		if seen[start] == 1 or blocked[start] == 1:
			continue
		var stack: Array = [start]
		var comp: Array = []
		seen[start] = 1
		while not stack.is_empty():
			var i: int = stack.pop_back()
			comp.append(i)
			var x: int = i % gw
			var y: int = i / gw
			for d in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
				var nx: int = x + d[0]
				var ny: int = y + d[1]
				if nx < 0 or ny < 0 or nx >= gw or ny >= gh:
					continue
				var j: int = ny * gw + nx
				if seen[j] == 0 and blocked[j] == 0:
					seen[j] = 1
					stack.append(j)
		if comp.size() < min_walk:
			for k in comp:
				blocked[k] = 1


func _merge_rects(blocked: PackedByteArray, gw: int, gh: int) -> Array:
	var used := PackedByteArray()
	used.resize(gw * gh)
	var rects: Array = []
	for y in range(gh):
		var x: int = 0
		while x < gw:
			var i: int = y * gw + x
			if blocked[i] == 0 or used[i] == 1:
				x += 1
				continue
			var x1: int = x
			while x1 + 1 < gw and blocked[y * gw + x1 + 1] == 1 and used[y * gw + x1 + 1] == 0:
				x1 += 1
			var y1: int = y
			var grow: bool = true
			while grow and y1 + 1 < gh:
				for xx in range(x, x1 + 1):
					var j: int = (y1 + 1) * gw + xx
					if blocked[j] == 0 or used[j] == 1:
						grow = false
						break
				if grow:
					y1 += 1
			for yy in range(y, y1 + 1):
				for xx2 in range(x, x1 + 1):
					used[yy * gw + xx2] = 1
			rects.append(Rect2i(x, y, x1 - x + 1, y1 - y + 1))
			x = x1 + 1
	return rects


## Solo interesan las celdas solidas cercanas a zonas caminables: el resto
## nunca se toca y no necesita colision.
func _edge_only(blocked: PackedByteArray, gw: int, gh: int, band: int) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(gw * gh)
	for y in range(gh):
		for x in range(gw):
			if blocked[y * gw + x] == 0:
				continue
			var near: bool = false
			for dy in range(-band, band + 1):
				for dx in range(-band, band + 1):
					var nx: int = x + dx
					var ny: int = y + dy
					if nx < 0 or ny < 0 or nx >= gw or ny >= gh:
						continue
					if blocked[ny * gw + nx] == 0:
						near = true
						break
				if near:
					break
			out[y * gw + x] = 1 if near else 0
	return out


# ================================================================ escena

func _build(cfg: Dictionary) -> void:
	var tex: Texture2D = load(String(cfg["image"])) as Texture2D
	var img: Image = Image.load_from_file(ProjectSettings.globalize_path(String(cfg["image"])))
	img.convert(Image.FORMAT_RGBA8)
	var s: int = int(cfg["scale"])
	var cell: int = int(cfg["cell"])
	var iw: int = img.get_width()
	var ih: int = img.get_height()
	var gw: int = int(ceil(float(iw) / cell))
	var gh: int = int(ceil(float(ih) / cell))

	_op_img = img
	var water_path: String = "res://assets/maps/" + String(cfg["name"]).to_lower() + "_agua.png"
	_op_water = null
	if FileAccess.file_exists(water_path):
		_op_water = Image.load_from_file(ProjectSettings.globalize_path(water_path))
		_op_water.convert(Image.FORMAT_RGBA8)
	var blocked: PackedByteArray = _classify(cfg, img, gw, gh)
	_apply_ops(cfg, blocked, gw, gh)
	if String(cfg["mode"]) != "rects":
		_clean(blocked, gw, gh, 40)
		_apply_ops_walk_only(cfg, blocked, gw, gh)
	# El agua es solida (salvo los puentes); la cloaca del castillo se vadea.
	if _op_water != null and String(cfg["name"]) != "Castillo":
		for gy in range(gh):
			for gx in range(gw):
				var wc: int = 0
				var tot: int = 0
				for py in range(gy * cell, mini((gy + 1) * cell, ih)):
					for px in range(gx * cell, mini((gx + 1) * cell, iw)):
						tot += 1
						var m: Color = _op_water.get_pixel(px, py)
						if m.r > 0.5 or m.g > 0.5:
							wc += 1
				if tot > 0 and float(wc) / tot >= 0.5:
					blocked[gy * gw + gx] = 1
		_apply_bridges(cfg, blocked, gw, gh)
	# Borde exterior siempre solido.
	for x in range(gw):
		blocked[x] = 1
		blocked[(gh - 1) * gw + x] = 1
	for y in range(gh):
		blocked[y * gw] = 1
		blocked[y * gw + gw - 1] = 1
	# Las salidas abren el borde.
	for door in cfg["doors"]:
		var dr: Rect2 = door["rect"]
		for gy in range(gh):
			for gx in range(gw):
				if dr.has_point(Vector2((gx + 0.5) * cell, (gy + 0.5) * cell)):
					blocked[gy * gw + gx] = 0
	var solid: PackedByteArray = _edge_only(blocked, gw, gh, 3)
	_snap_points(cfg, blocked, gw, gh)

	var root := Node2D.new()
	root.name = String(cfg["name"])
	root.set_script(load(String(cfg.get("script", "res://scripts/world_map.gd"))) as Script)
	var root_props: Dictionary = cfg.get("root_props", {})
	for rk in root_props.keys():
		var rv: Variant = root_props[rk]
		root.set(rk, rv * s if rv is Vector2 else rv)
	root.set("map_width_tiles", iw)
	root.set("map_height_tiles", ih)
	root.set("tile_size", s)

	# Suelo y agua: TileMaps con los tiles recortados de la ilustracion
	# (ver make_map_fx_assets.gd). El agua va en su capa con shader animado.
	var base: String = "res://assets/maps/" + String(cfg["name"]).to_lower()
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(base + "_tiles.json"))
	var tw: int = int(layout["w"])
	var th: int = int(layout["h"])
	var ts: TileSet = _map_tileset(base, int(layout["count"]))
	var suelo: TileMap = _new_tilemap(root, "Suelo", ts)
	var agua: TileMap = _new_tilemap(root, "Agua", ts)
	var wmat := ShaderMaterial.new()
	wmat.shader = load("res://shaders/water_tiles.gdshader") as Shader
	wmat.set_shader_parameter("noise_a", _noise_texture(11, 0.0))
	wmat.set_shader_parameter("noise_b", _noise_texture(29, 0.0))
	wmat.set_shader_parameter("force_water", true)
	wmat.set_shader_parameter("glint_strength", 0.18)
	wmat.set_shader_parameter("wave_strength", 0.06)
	var ground: Dictionary = cfg.get("ground", {})
	wmat.set_shader_parameter("flow", ground.get("water_flow", Vector2(0, 0.03)))
	agua.material = wmat
	var cells_arr: Array = layout["cells"]
	var water_arr: Array = layout["water"]
	for i in range(cells_arr.size()):
		var c := Vector2i(i % tw, i / tw)
		var t: int = int(cells_arr[i])
		var target: TileMap = agua if int(water_arr[i]) == 1 else suelo
		target.set_cell(0, c, 0, Vector2i(t % 64, t / 64))

	# Colision: capa TileMap propia (roja y semitransparente en el editor,
	# invisible en el juego). Una celda es solida si la mitad de su area lo es.
	# Celdas de 16 px (la mitad de un tile) para que los bordes sean precisos.
	var col: TileMap = _new_tilemap(root, "Colision", _collision_tileset())
	col.z_index = 5
	for ty in range(th * 2):
		for tx in range(tw * 2):
			var hits: int = 0
			for sy in range(4):
				for sx in range(4):
					var px: float = (tx * 16 + (sx + 0.5) * 4) / float(s)
					var py: float = (ty * 16 + (sy + 0.5) * 4) / float(s)
					var gx: int = clampi(int(px / cell), 0, gw - 1)
					var gy: int = clampi(int(py / cell), 0, gh - 1)
					if blocked[gy * gw + gx] == 1:
						hits += 1
			if hits >= 8:
				col.set_cell(0, Vector2i(tx, ty), 0, Vector2i(0, 0))
	var rects: Array = col.get_used_cells(0)

	# Capa superior (solo visual): parte alta de arboles, tejados y muros por
	# encima del jugador. No toca las colisiones.
	_build_overlay(root, cfg, base, layout, blocked, gw, gh, cell, s, iw, ih)

	# Salidas.
	var doors := Node2D.new()
	doors.name = "Salidas"
	root.add_child(doors)
	doors.owner = root
	for door in cfg["doors"]:
		var area := Area2D.new()
		area.name = String(door["name"])
		area.set_script(load(DOOR_SCRIPT) as Script)
		area.set("target_scene", String(door["target"]))
		area.set("target_spawn", String(door["spawn"]))
		area.set("label_text", String(door["label"]))
		area.set("requires_portal", bool(door.get("locked", false)))
		area.collision_layer = 0
		area.collision_mask = 2
		var dr2: Rect2 = door["rect"]
		area.position = (dr2.position + dr2.size * 0.5) * s
		doors.add_child(area)
		area.owner = root
		var dshape := RectangleShape2D.new()
		dshape.size = dr2.size * s
		var dcs := CollisionShape2D.new()
		dcs.name = "CollisionShape2D"
		dcs.shape = dshape
		area.add_child(dcs)
		dcs.owner = root
		var label := Label.new()
		label.name = "Rotulo"
		label.text = String(door["label"])
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.size = Vector2(220, 24)
		label.position = Vector2(-110, -dr2.size.y * s * 0.5 - 30)
		label.add_theme_font_size_override("font_size", 14)
		label.add_theme_color_override("font_color", Color(1, 0.92, 0.6))
		label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
		label.add_theme_constant_override("outline_size", 4)
		area.add_child(label)
		label.owner = root

	# Puntos de aparicion.
	var entries := Node2D.new()
	entries.name = "Entradas"
	root.add_child(entries)
	entries.owner = root
	var spawns: Dictionary = cfg["spawns"]
	for sname in spawns.keys():
		var m := Marker2D.new()
		m.name = String(sname)
		m.position = (spawns[sname] as Vector2) * s
		entries.add_child(m)
		m.owner = root

	# Luces (antorchas).
	var lights: Array = cfg["lights"]
	if not lights.is_empty():
		var lroot := Node2D.new()
		lroot.name = "Luces"
		root.add_child(lroot)
		lroot.owner = root
		var warm: Texture2D = _light_texture()
		var li: int = 0
		for l in lights:
			var magic: bool = int(l[1]) == 1
			var pl := PointLight2D.new()
			pl.name = "Antorcha%d" % li
			pl.position = (l[0] as Vector2) * s
			pl.texture = warm
			pl.texture_scale = 1.3 if magic else 1.6
			pl.energy = 1.1 if magic else 0.9
			pl.color = Color(0.72, 0.42, 1.0) if magic else Color(1.0, 0.72, 0.38)
			pl.set_script(load("res://scripts/flicker_light.gd") as Script)
			pl.set("base_energy", pl.energy)
			pl.set("amount", 0.12 if magic else 0.22)
			pl.set("speed", 3.0 if magic else 8.0)
			lroot.add_child(pl)
			pl.owner = root
			var p: CPUParticles2D = _fx_magic() if magic else _fx_embers()
			p.position = Vector2(0, -6)
			pl.add_child(p)
			p.owner = root
			li += 1

	var player: CharacterBody2D = Kit.add_player(root, (cfg["player"] as Vector2) * s)

	# Gestor de misiones (antes que NPCs y HUD para que lo encuentren).
	if cfg.has("quests"):
		var qm := Node.new()
		qm.name = "QuestManager"
		qm.set_script(load("res://scripts/quest_manager.gd") as Script)
		var qlist: Array = []
		for qp in cfg["quests"]:
			qlist.append(load(String(qp)))
		qm.set("quests", qlist)
		root.add_child(qm)
		qm.owner = root

	var npcs := Node2D.new()
	npcs.name = "NPCs"
	root.add_child(npcs)
	npcs.owner = root
	for n in cfg["npcs"]:
		Kit.add_npc(npcs, String(n[0]), String(n[1]), (n[2] as Vector2) * s,
			String(n[3]), int(n[4]), String(n[5]))
		if n.size() > 6:
			_apply_extras(npcs.get_node(String(n[0])), n[6])

	var enemies := Node2D.new()
	enemies.name = "Enemigos"
	root.add_child(enemies)
	enemies.owner = root
	for e in cfg["enemies"]:
		Kit.add_enemy(enemies, String(e[0]), String(e[1]), String(e[2]),
			(e[3] as Vector2) * s, String(e[4]), e[5] as Color)
		if e.size() > 6:
			_apply_extras(enemies.get_node(String(e[0])), e[6])

	# Objetos recogibles: [nombre, rotulo, item_id, objeto de inventario, posicion].
	if cfg.has("items"):
		var objs := Node2D.new()
		objs.name = "Objetos"
		root.add_child(objs)
		objs.owner = root
		var col_scene: PackedScene = load("res://scenes/collectible.tscn") as PackedScene
		for it in cfg["items"]:
			var c2: Node2D = col_scene.instantiate()
			c2.name = String(it[0])
			c2.set("item_name", String(it[1]))
			c2.set("item_id", StringName(it[2]))
			c2.set("inventory_item", String(it[3]))
			c2.position = (it[4] as Vector2) * s
			objs.add_child(c2)
			c2.owner = root

	# Rocas con mineral de hierro y forja.
	if cfg.has("rocks"):
		var rocks := Node2D.new()
		rocks.name = "Rocas"
		root.add_child(rocks)
		rocks.owner = root
		var ri: int = 0
		for rp in cfg["rocks"]:
			var rock := StaticBody2D.new()
			rock.name = "Roca%d" % ri
			rock.set_script(load("res://scripts/mine_rock.gd") as Script)
			var rpos: Vector2 = rp if rp is Vector2 else rp[0]
			if rp is Array:
				rock.set("ore_item", String(rp[1]))
			rock.position = rpos * s
			rocks.add_child(rock)
			rock.owner = root
			ri += 1
	if cfg.has("bonfires"):
		var bfs := Node2D.new()
		bfs.name = "Hogueras"
		root.add_child(bfs)
		bfs.owner = root
		var bi: int = 0
		for bf in cfg["bonfires"]:
			var b := Area2D.new()
			b.name = "Hoguera%d" % bi
			b.set_script(load("res://scripts/bonfire.gd") as Script)
			b.position = (bf[0] as Vector2) * s
			b.set("draw_fire", bool(bf[1]))
			b.set("bonfire_name", String(bf[2]))
			bfs.add_child(b)
			b.owner = root
			bi += 1
	if cfg.has("forge"):
		var forge := Area2D.new()
		forge.name = "Forja"
		forge.set_script(load("res://scripts/forge.gd") as Script)
		forge.position = (cfg["forge"] as Vector2) * s
		root.add_child(forge)
		forge.owner = root

	var cm := CanvasModulate.new()
	cm.name = "Ambiente"
	cm.color = cfg["modulate"]
	root.add_child(cm)
	cm.owner = root

	_add_fx(root, player, cfg, s)

	var dialog_scene: PackedScene = load("res://scenes/dialog_ui.tscn") as PackedScene
	if dialog_scene != null:
		var dialog: Node = dialog_scene.instantiate()
		dialog.name = "DialogUI"
		dialog.set("layer", 12)
		root.add_child(dialog)
		dialog.owner = root

	Kit.add_hud(root, player, float(cfg["minimap_zoom"]))

	_validate(cfg, blocked, gw, gh)
	if _debug_dir != "":
		_save_debug(cfg, img, blocked, solid, gw, gh)
	print(cfg["name"], ": ", rects.size(), " rectangulos de colision")
	Kit.save_scene(root, String(cfg["path"]), String(cfg["name"]))


## Puentes: zonas "walk" pequenas (no las areas grandes) que se reabren
## despues de marcar el agua como solida.
func _apply_bridges(cfg: Dictionary, blocked: PackedByteArray, gw: int, gh: int) -> void:
	var small: Dictionary = cfg.duplicate()
	var ops: Array = []
	for op in cfg["ops"]:
		if String(op[0]) == "walk" and op[1] is Rect2 and (op[1] as Rect2).get_area() <= 12000.0:
			ops.append(op)
	small["ops"] = ops
	_apply_ops(small, blocked, gw, gh)


## Tras limpiar el ruido se vuelven a aplicar solo las zonas caminables
## declaradas (puentes, escaleras...) por si la limpieza las borro.
func _apply_ops_walk_only(cfg: Dictionary, blocked: PackedByteArray, gw: int, gh: int) -> void:
	var walk_only: Dictionary = cfg.duplicate()
	var ops: Array = []
	for op in cfg["ops"]:
		if String(op[0]) == "walk":
			ops.append(op)
	walk_only["ops"] = ops
	_apply_ops(walk_only, blocked, gw, gh)


# ================================================================ ambiente

var _soft_cache: Texture2D = null
var _streak_cache: Texture2D = null


func _noise_texture(seed: int, _freq: float) -> Texture2D:
	var names: Dictionary = {11: "noise_a", 29: "noise_b", 7: "noise_post"}
	return load("res://shaders/%s.png" % names[seed]) as Texture2D


func _soft() -> Texture2D:
	if _soft_cache == null:
		var grad := Gradient.new()
		grad.set_color(0, Color(1, 1, 1, 1))
		grad.set_color(1, Color(1, 1, 1, 0))
		var gt := GradientTexture2D.new()
		gt.gradient = grad
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.5, 0.5)
		gt.fill_to = Vector2(1.0, 0.5)
		gt.width = 64
		gt.height = 64
		_soft_cache = gt
	return _soft_cache


func _streak() -> Texture2D:
	if _streak_cache == null:
		var grad := Gradient.new()
		grad.set_color(0, Color(1, 1, 1, 0))
		grad.set_color(1, Color(1, 1, 1, 0))
		grad.add_point(0.5, Color(1, 1, 1, 1))
		var gt := GradientTexture2D.new()
		gt.gradient = grad
		gt.width = 14
		gt.height = 2
		_streak_cache = gt
	return _streak_cache


func _ramp(points: Array) -> Gradient:
	# points: [offset, Color, offset, Color, ...]
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([points[0], points[2]])
	g.colors = PackedColorArray([points[1], points[3]])
	for i in range(4, points.size(), 2):
		g.add_point(points[i], points[i + 1])
	return g


func _particles(pname: String, amount: int, lifetime: float) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.name = pname
	p.amount = amount
	p.lifetime = lifetime
	p.local_coords = false
	p.preprocess = lifetime
	p.randomness = 0.5
	return p


func _additive() -> CanvasItemMaterial:
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return m


func _fx_embers() -> CPUParticles2D:
	var p := _particles("Brasas", 6, 1.4)
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 4.0
	p.direction = Vector2(0, -1)
	p.spread = 25.0
	p.gravity = Vector2(4, -14)
	p.initial_velocity_min = 12.0
	p.initial_velocity_max = 30.0
	p.scale_amount_min = 1.5
	p.scale_amount_max = 3.0
	p.color_ramp = _ramp([0.0, Color(1, 0.85, 0.35, 1), 1.0, Color(1, 0.3, 0.05, 0)])
	p.material = _additive()
	return p


func _fx_magic() -> CPUParticles2D:
	var p := _particles("Magia", 9, 2.4)
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 8.0
	p.direction = Vector2(0, -1)
	p.spread = 40.0
	p.gravity = Vector2(0, -6)
	p.initial_velocity_min = 6.0
	p.initial_velocity_max = 16.0
	p.tangential_accel_min = 8.0
	p.tangential_accel_max = 18.0
	p.scale_amount_min = 1.5
	p.scale_amount_max = 3.0
	p.color_ramp = _ramp([0.0, Color(0.85, 0.55, 1, 0), 1.0, Color(0.5, 0.2, 1, 0),
		0.2, Color(0.85, 0.6, 1, 1)])
	p.material = _additive()
	return p


func _fx_smoke() -> CPUParticles2D:
	var p := _particles("Humo", 12, 5.0)
	p.texture = _soft()
	p.direction = Vector2(0, -1)
	p.spread = 12.0
	p.gravity = Vector2(7, -3)
	p.initial_velocity_min = 14.0
	p.initial_velocity_max = 24.0
	p.scale_amount_min = 0.25
	p.scale_amount_max = 0.4
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.6))
	curve.add_point(Vector2(1, 2.2))
	p.scale_amount_curve = curve
	p.color_ramp = _ramp([0.0, Color(0.85, 0.85, 0.85, 0), 1.0, Color(0.7, 0.7, 0.72, 0),
		0.15, Color(0.82, 0.82, 0.82, 0.45)])
	return p


func _fx_sparks() -> CPUParticles2D:
	var p := _particles("Chispas", 10, 0.8)
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 6.0
	p.direction = Vector2(0, -1)
	p.spread = 50.0
	p.gravity = Vector2(0, 170)
	p.initial_velocity_min = 50.0
	p.initial_velocity_max = 110.0
	p.scale_amount_min = 1.5
	p.scale_amount_max = 2.5
	p.color_ramp = _ramp([0.0, Color(1, 0.95, 0.5, 1), 1.0, Color(1, 0.35, 0.05, 0)])
	p.material = _additive()
	return p


func _fx_fire() -> CPUParticles2D:
	var p := _particles("Fuego", 24, 0.8)
	p.texture = _soft()
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(9, 3)
	p.direction = Vector2(0, -1)
	p.spread = 10.0
	p.gravity = Vector2(0, -30)
	p.initial_velocity_min = 18.0
	p.initial_velocity_max = 36.0
	p.scale_amount_min = 0.25
	p.scale_amount_max = 0.42
	var curve := Curve.new()
	curve.add_point(Vector2(0, 1))
	curve.add_point(Vector2(1, 0.2))
	p.scale_amount_curve = curve
	p.color_ramp = _ramp([0.0, Color(1, 0.95, 0.6, 0.9), 1.0, Color(0.6, 0.1, 0.02, 0),
		0.45, Color(1, 0.55, 0.12, 0.75)])
	p.material = _additive()
	return p


## Particulas que rodean siempre al jugador (hijas del Player, en coordenadas
## del mundo): hojas, polen, arena, calima y motas de polvo.
func _ambient_particles(kind: String) -> CPUParticles2D:
	var p: CPUParticles2D
	match kind:
		"leaves":
			p = _particles("Hojas", 18, 10.0)
			p.emission_rect_extents = Vector2(760, 460)
			p.direction = Vector2(1, 0.35)
			p.spread = 18.0
			p.gravity = Vector2(0, 6)
			p.initial_velocity_min = 22.0
			p.initial_velocity_max = 45.0
			p.angular_velocity_min = -140.0
			p.angular_velocity_max = 140.0
			p.angle_min = 0.0
			p.angle_max = 360.0
			p.scale_amount_min = 3.0
			p.scale_amount_max = 4.5
			p.color_initial_ramp = _ramp([0.0, Color(0.45, 0.7, 0.2, 0.9),
				1.0, Color(0.9, 0.65, 0.2, 0.9), 0.5, Color(0.75, 0.8, 0.25, 0.9)])
		"pollen":
			p = _particles("Polen", 40, 7.0)
			p.emission_rect_extents = Vector2(760, 460)
			p.direction = Vector2(1, -0.2)
			p.spread = 180.0
			p.gravity = Vector2(2, -2)
			p.initial_velocity_min = 3.0
			p.initial_velocity_max = 10.0
			p.scale_amount_min = 1.0
			p.scale_amount_max = 2.2
			p.color_ramp = _ramp([0.0, Color(1, 1, 0.85, 0), 1.0, Color(1, 1, 0.85, 0),
				0.5, Color(1, 1, 0.85, 0.7)])
			p.material = _additive()
		"sand":
			p = _particles("ArenaViento", 150, 2.6)
			p.texture = _streak()
			p.particle_flag_align_y = false
			p.emission_rect_extents = Vector2(800, 480)
			p.direction = Vector2(1, 0.08)
			p.spread = 4.0
			p.gravity = Vector2(0, 4)
			p.initial_velocity_min = 170.0
			p.initial_velocity_max = 280.0
			p.scale_amount_min = 0.6
			p.scale_amount_max = 1.4
			p.color_ramp = _ramp([0.0, Color(1, 0.92, 0.7, 0), 1.0, Color(1, 0.92, 0.7, 0),
				0.3, Color(1, 0.92, 0.7, 0.55)])
		"dust":
			p = _particles("Calima", 10, 8.0)
			p.texture = _soft()
			p.emission_rect_extents = Vector2(800, 480)
			p.direction = Vector2(1, 0.05)
			p.spread = 6.0
			p.initial_velocity_min = 45.0
			p.initial_velocity_max = 75.0
			p.scale_amount_min = 3.0
			p.scale_amount_max = 5.0
			p.color_ramp = _ramp([0.0, Color(1, 0.9, 0.7, 0), 1.0, Color(1, 0.9, 0.7, 0),
				0.5, Color(1, 0.9, 0.7, 0.10)])
		_:
			p = _particles("MotasPolvo", 45, 8.0)
			p.emission_rect_extents = Vector2(680, 420)
			p.direction = Vector2(0, -1)
			p.spread = 180.0
			p.gravity = Vector2(0, -1)
			p.initial_velocity_min = 2.0
			p.initial_velocity_max = 8.0
			p.scale_amount_min = 1.0
			p.scale_amount_max = 2.0
			p.color_ramp = _ramp([0.0, Color(1, 0.85, 0.6, 0), 1.0, Color(1, 0.85, 0.6, 0),
				0.5, Color(1, 0.85, 0.6, 0.45)])
			p.material = _additive()
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	return p


func _add_fx(root: Node2D, player: Node2D, cfg: Dictionary, s: int) -> void:
	var fx_root := Node2D.new()
	fx_root.name = "Efectos"
	root.add_child(fx_root)
	fx_root.owner = root
	var warm: Texture2D = _light_texture()
	var i: int = 0
	for fx in cfg.get("fx", []):
		var kind: String = fx[0]
		var pos: Vector2 = (fx[1] as Vector2) * s
		var node: Node2D = null
		match kind:
			"smoke":
				node = _fx_smoke()
			"sparks":
				node = _fx_sparks()
			"fire":
				node = _fx_fire()
			"embers":
				node = _fx_embers()
			"light":
				var pl := PointLight2D.new()
				pl.texture = warm
				pl.color = fx[2]
				pl.energy = fx[3]
				pl.texture_scale = fx[4]
				pl.set_script(load("res://scripts/flicker_light.gd") as Script)
				pl.set("base_energy", float(fx[3]))
				node = pl
			"sound":
				var snd := Node2D.new()
				snd.set_script(load("res://scripts/ambient_sound.gd") as Script)
				snd.set("kind", String(fx[2]))
				snd.set("volume_db", float(fx[3]))
				snd.set("max_distance", float(fx[4]))
				node = snd
		if node == null:
			continue
		node.name = "%s%d" % [kind.capitalize(), i]
		node.position = pos
		fx_root.add_child(node)
		node.owner = root
		i += 1

	# Efectos y sonidos que acompanan al jugador.
	for kind2 in cfg.get("ambient", []):
		var ap: CPUParticles2D = _ambient_particles(String(kind2))
		player.add_child(ap)
		ap.owner = root
	for snd_cfg in cfg.get("ambient_sounds", []):
		var gs := Node2D.new()
		gs.name = "Ambiente" + String(snd_cfg[0]).capitalize()
		gs.set_script(load("res://scripts/ambient_sound.gd") as Script)
		gs.set("kind", String(snd_cfg[0]))
		gs.set("volume_db", float(snd_cfg[1]))
		gs.set("max_distance", 0.0)
		player.add_child(gs)
		gs.owner = root
	if cfg.has("player_light"):
		var pl2 := PointLight2D.new()
		pl2.name = "LuzJugador"
		pl2.texture = warm
		var plc: Array = cfg["player_light"]
		pl2.energy = plc[0]
		pl2.texture_scale = plc[1]
		pl2.color = plc[2]
		player.add_child(pl2)
		pl2.owner = root

	# Post-procesado de pantalla (por debajo del HUD).
	var layer := CanvasLayer.new()
	layer.name = "PostFX"
	layer.layer = 10
	root.add_child(layer)
	layer.owner = root
	var rect := ColorRect.new()
	rect.name = "Filtro"
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/postfx.gdshader") as Shader
	mat.set_shader_parameter("noise_tex", _noise_texture(7, 0.03))
	var post: Dictionary = cfg.get("postfx", {})
	for key in post.keys():
		mat.set_shader_parameter(key, post[key])
	rect.material = mat
	layer.add_child(rect)
	rect.owner = root


func _light_texture() -> Texture2D:
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 1))
	grad.set_color(1, Color(1, 1, 1, 0))
	grad.add_point(0.45, Color(1, 1, 1, 0.45))
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 256
	gt.height = 256
	return gt


## Comprueba que los puntos importantes caen en celdas caminables y que todos
## estan conectados con la posicion inicial del jugador.
func _validate(cfg: Dictionary, blocked: PackedByteArray, gw: int, gh: int) -> void:
	var cell: int = int(cfg["cell"])
	var start: Vector2 = cfg["player"]
	var reach: Dictionary = _flood(blocked, gw, gh, Vector2i(int(start.x) / cell, int(start.y) / cell))
	var checks: Array = [["player", start]]
	var spawns: Dictionary = cfg["spawns"]
	for k in spawns.keys():
		checks.append(["spawn " + String(k), spawns[k]])
	for n in cfg["npcs"]:
		checks.append(["npc " + String(n[0]), n[2]])
	for e in cfg["enemies"]:
		checks.append(["enemy " + String(e[0]), e[3]])
	for d in cfg["doors"]:
		var dr: Rect2 = d["rect"]
		checks.append(["door " + String(d["name"]), dr.get_center()])
	for it in cfg.get("items", []):
		checks.append(["item " + String(it[0]), it[4]])
	for bf in cfg.get("bonfires", []):
		checks.append(["hoguera (reaparicion)", (bf[0] as Vector2) + Vector2(0, 46.0 / float(cfg["scale"]))])
	for rp in cfg.get("rocks", []):
		checks.append(["roca", (rp if rp is Vector2 else rp[0]) + Vector2(0, 14)])
	var rprops: Dictionary = cfg.get("root_props", {})
	for k in ["portal_position", "mystic_position"]:
		if rprops.has(k):
			checks.append([k, rprops[k]])
	for c in checks:
		var p: Vector2 = c[1]
		var g := Vector2i(int(p.x) / cell, int(p.y) / cell)
		var ok_cell: bool = blocked[g.y * gw + g.x] == 0
		var ok_reach: bool = reach.has(g)
		if not ok_cell or not ok_reach:
			print("  AVISO ", cfg["name"], " ", c[0], " ", p, " caminable=", ok_cell,
				" alcanzable=", ok_reach)


func _flood(blocked: PackedByteArray, gw: int, gh: int, start: Vector2i) -> Dictionary:
	var seen: Dictionary = {}
	if blocked[start.y * gw + start.x] == 1:
		return seen
	var stack: Array = [start]
	seen[start] = true
	while not stack.is_empty():
		var c: Vector2i = stack.pop_back()
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + d
			if n.x < 0 or n.y < 0 or n.x >= gw or n.y >= gh or seen.has(n):
				continue
			if blocked[n.y * gw + n.x] == 1:
				continue
			seen[n] = true
			stack.append(n)
	return seen


func _save_debug(cfg: Dictionary, img: Image, blocked: PackedByteArray,
		solid: PackedByteArray, gw: int, gh: int) -> void:
	var cell: int = int(cfg["cell"])
	var out: Image = img.duplicate() as Image
	var start: Vector2 = cfg["player"]
	var reach: Dictionary = _flood(blocked, gw, gh, Vector2i(int(start.x) / cell, int(start.y) / cell))
	for gy in range(gh):
		for gx in range(gw):
			var tint: Color = Color(0, 0, 0, 0)
			if solid[gy * gw + gx] == 1:
				tint = Color(1, 0, 0, 0.45)
			elif blocked[gy * gw + gx] == 1:
				tint = Color(1, 0, 0, 0.18)
			elif blocked[gy * gw + gx] == 0 and not reach.has(Vector2i(gx, gy)):
				tint = Color(1, 0, 1, 0.35)
			if tint.a == 0:
				continue
			for py in range(gy * cell, mini((gy + 1) * cell, out.get_height())):
				for px in range(gx * cell, mini((gx + 1) * cell, out.get_width())):
					out.set_pixel(px, py, out.get_pixel(px, py).blend(tint))
	for d in cfg["doors"]:
		var dr: Rect2 = d["rect"]
		for py2 in range(int(dr.position.y), int(dr.end.y)):
			for px2 in range(int(dr.position.x), int(dr.end.x)):
				if px2 < out.get_width() and py2 < out.get_height():
					out.set_pixel(px2, py2, out.get_pixel(px2, py2).blend(Color(0, 0.5, 1, 0.6)))
	var pts: Array = [cfg["player"]]
	for k in (cfg["spawns"] as Dictionary).values():
		pts.append(k)
	for n in cfg["npcs"]:
		pts.append(n[2])
	for e in cfg["enemies"]:
		pts.append(e[3])
	for p in pts:
		var v: Vector2 = p
		for dy in range(-3, 4):
			for dx in range(-3, 4):
				var x: int = int(v.x) + dx
				var y: int = int(v.y) + dy
				if x >= 0 and y >= 0 and x < out.get_width() and y < out.get_height():
					out.set_pixel(x, y, Color(0, 1, 0))
	if out.get_width() < 900:
		out.resize(out.get_width() * 2, out.get_height() * 2, Image.INTERPOLATE_NEAREST)
	out.save_png(_debug_dir.path_join("debug_" + String(cfg["name"]) + ".png"))


# ================================================================ tilesets

func _map_tileset(base: String, count: int) -> TileSet:
	var path: String = "res://assets/tilesets/" + base.get_file() + "_tiles.tres"
	var ts := TileSet.new()
	ts.tile_size = Vector2i(32, 32)
	var src := TileSetAtlasSource.new()
	src.texture = load(base + "_atlas.png") as Texture2D
	src.texture_region_size = Vector2i(32, 32)
	ts.add_source(src, 0)
	for i in range(count):
		src.create_tile(Vector2i(i % 64, i / 64))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/tilesets"))
	ResourceSaver.save(ts, path)
	return load(path) as TileSet


func _collision_tileset() -> TileSet:
	var path: String = "res://assets/tilesets/colision16.tres"
	if ResourceLoader.exists(path):
		return load(path) as TileSet
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	img.fill(Color(1, 0.1, 0.1, 0.35))
	var ts := TileSet.new()
	ts.tile_size = Vector2i(16, 16)
	ts.add_physics_layer()
	ts.set_physics_layer_collision_layer(0, 1)
	ts.set_physics_layer_collision_mask(0, 0)
	var src := TileSetAtlasSource.new()
	src.texture = ImageTexture.create_from_image(img)
	src.texture_region_size = Vector2i(16, 16)
	ts.add_source(src, 0)
	src.create_tile(Vector2i(0, 0))
	var data: TileData = src.get_tile_data(Vector2i(0, 0), 0)
	data.add_collision_polygon(0)
	data.set_collision_polygon_points(0, 0, PackedVector2Array([Vector2(-8, -8),
		Vector2(8, -8), Vector2(8, 8), Vector2(-8, 8)]))
	ResourceSaver.save(ts, path)
	return load(path) as TileSet


func _new_tilemap(root: Node, lname: String, ts: TileSet) -> TileMap:
	var tm := TileMap.new()
	tm.name = lname
	tm.tile_set = ts
	tm.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tm.set_layer_name(0, lname)
	root.add_child(tm)
	tm.owner = root
	return tm


## Propiedades extra de NPC/enemigo: rutas .png/.tres se cargan como recurso.
func _apply_extras(node: Node, extras: Dictionary) -> void:
	for k in extras.keys():
		var v: Variant = extras[k]
		if v is String and (String(v).ends_with(".png") or String(v).ends_with(".tres")):
			v = load(String(v))
		node.set(k, v)

## Mueve personajes, objetos, rocas, hogueras y entradas a la casilla
## alcanzable mas cercana (si caen sobre algo solido) y avisa del ajuste.
func _snap_points(cfg: Dictionary, blocked: PackedByteArray, gw: int, gh: int) -> void:
	var cell: int = int(cfg["cell"])
	var start: Vector2 = cfg["player"]
	var reach: Dictionary = _flood(blocked, gw, gh, Vector2i(int(start.x) / cell, int(start.y) / cell))
	var snap := func(p: Vector2, label: String) -> Vector2:
		var g := Vector2i(int(p.x) / cell, int(p.y) / cell)
		if reach.has(g):
			return p
		for r in range(1, 14):
			var best: Vector2i = Vector2i(-1, -1)
			var best_d: float = INF
			for dy in range(-r, r + 1):
				for dx in range(-r, r + 1):
					var q := g + Vector2i(dx, dy)
					if reach.has(q):
						var d: float = Vector2(dx, dy).length()
						if d < best_d:
							best_d = d
							best = q
			if best.x >= 0:
				var np := Vector2((best.x + 0.5) * cell, (best.y + 0.5) * cell)
				print("  ajuste ", cfg["name"], " ", label, " ", p, " -> ", np)
				return np
		return p
	for n in cfg.get("npcs", []):
		n[2] = snap.call(n[2], String(n[0]))
	for e in cfg.get("enemies", []):
		e[3] = snap.call(e[3], String(e[0]))
	for it in cfg.get("items", []):
		it[4] = snap.call(it[4], String(it[0]))
	var spawns: Dictionary = cfg.get("spawns", {})
	for k in spawns.keys():
		spawns[k] = snap.call(spawns[k], String(k))
	var lift: float = 46.0 / float(cfg["scale"])
	for bf in cfg.get("bonfires", []):
		bf[0] = snap.call((bf[0] as Vector2) + Vector2(0, lift), "hoguera") - Vector2(0, lift)
	var rocks: Array = cfg.get("rocks", [])
	for i in range(rocks.size()):
		var rp: Variant = rocks[i]
		var pos: Vector2 = rp if rp is Vector2 else rp[0]
		pos = snap.call(pos + Vector2(0, 14), "roca") - Vector2(0, 14)
		if rp is Vector2:
			rocks[i] = pos
		else:
			rp[0] = pos
	var props: Dictionary = cfg.get("root_props", {})
	if String(cfg["name"]) != "Castillo":
		for k2 in ["portal_position", "mystic_position"]:
			if props.has(k2):
				props[k2] = snap.call(props[k2], k2)

# ================================================================ capa superior

## Genera <mapa>_superior_atlas.png con los pixeles de los obstaculos que
## quedan a mas de OVERLAY_BAND px (mundo) por encima de su borde inferior, y
## una TileMap "Superior" con z_index alto. El agua no entra (sigue animada).
## La primera vez solo escribe el PNG: hay que reimportar y volver a generar.
const OVERLAY_BAND: float = 46.0


func _build_overlay(root: Node2D, cfg: Dictionary, base: String, layout: Dictionary,
		blocked: PackedByteArray, gw: int, gh: int, cell: int, s: int, iw: int, ih: int) -> void:
	if not bool(cfg.get("overlay", true)):
		return
	var tw: int = int(layout["w"])
	var th: int = int(layout["h"])
	var atlas := Image.load_from_file(ProjectSettings.globalize_path(base + "_atlas.png"))
	atlas.convert(Image.FORMAT_RGBA8)
	# Altura de cada columna solida por debajo de cada celda (en celdas).
	var below := PackedInt32Array()
	below.resize(gw * gh)
	for gx in range(gw):
		var run: int = 0
		for gy in range(gh - 1, -1, -1):
			run = run + 1 if blocked[gy * gw + gx] == 1 else 0
			below[gy * gw + gx] = run
	var cells_arr: Array = layout["cells"]
	var water_arr: Array = layout["water"]
	var index: Dictionary = {}
	var tiles: Array = []
	var placed: Array = []
	for ty in range(th):
		for tx in range(tw):
			if int(water_arr[ty * tw + tx]) == 1:
				continue
			var t: int = int(cells_arr[ty * tw + tx])
			var tile := Image.create(32, 32, false, Image.FORMAT_RGBA8)
			var any: bool = false
			for py in range(32):
				var wy: int = ty * 32 + py
				var oy: float = float(wy) / s
				var gy2: int = int(oy / cell)
				if gy2 >= gh:
					continue
				for px in range(32):
					var wx: int = tx * 32 + px
					var gx2: int = int(float(wx) / s / cell)
					if gx2 >= gw:
						continue
					var b: int = below[gy2 * gw + gx2]
					if b == 0:
						continue
					# Distancia (px de mundo) hasta el borde inferior del obstaculo.
					var dist: float = (float(b - 1) * cell + (float(gy2 + 1) * cell - oy)) * s
					if dist < OVERLAY_BAND:
						continue
					if _op_water != null:
						var m: Color = _op_water.get_pixel(mini(int(float(wx) / s), iw - 1), mini(int(oy), ih - 1))
						if m.r > 0.5 or m.g > 0.5:
							continue
					var c: Color = atlas.get_pixel((t % 64) * 32 + px, (t / 64) * 32 + py)
					tile.set_pixel(px, py, c)
					any = true
			if not any:
				continue
			var key: String = tile.get_data().hex_encode().md5_text()
			if not index.has(key):
				index[key] = tiles.size()
				tiles.append(tile)
			placed.append([Vector2i(tx, ty), int(index[key])])
	if tiles.is_empty():
		return
	var rows: int = int(ceil(float(tiles.size()) / 64.0))
	var out := Image.create(64 * 32, rows * 32, false, Image.FORMAT_RGBA8)
	for i in range(tiles.size()):
		out.blit_rect(tiles[i], Rect2i(0, 0, 32, 32), Vector2i((i % 64) * 32, (i / 64) * 32))
	var png: String = base + "_superior_atlas.png"
	var old_size := Vector2i.ZERO
	if FileAccess.file_exists(png):
		var oldimg := Image.load_from_file(ProjectSettings.globalize_path(png))
		old_size = oldimg.get_size()
	out.save_png(ProjectSettings.globalize_path(png))
	var tex: Texture2D = load(png) as Texture2D if ResourceLoader.exists(png) else null
	if tex == null or old_size != out.get_size():
		print("  ", cfg["name"], ": capa superior generada; reimporta (editor) y vuelve a ejecutar")
		if tex == null:
			return
	var ts := TileSet.new()
	ts.tile_size = Vector2i(32, 32)
	var src := TileSetAtlasSource.new()
	src.texture = tex
	src.texture_region_size = Vector2i(32, 32)
	ts.add_source(src, 0)
	for i2 in range(tiles.size()):
		src.create_tile(Vector2i(i2 % 64, i2 / 64))
	var ts_path: String = "res://assets/tilesets/" + base.get_file() + "_superior.tres"
	ResourceSaver.save(ts, ts_path)
	var tm := _new_tilemap(root, "Superior", load(ts_path) as TileSet)
	tm.z_index = 15
	for p in placed:
		tm.set_cell(0, p[0], 0, Vector2i(int(p[1]) % 64, int(p[1]) / 64))
	print("  ", cfg["name"], ": capa superior con ", tiles.size(), " tiles")