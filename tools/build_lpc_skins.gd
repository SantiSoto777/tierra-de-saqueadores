extends SceneTree
## Compone las skins de personajes a partir de las capas LPC descargadas en
## assets/lpc (Universal LPC Spritesheet Character Generator, CC-BY-SA / GPL;
## autores en assets/lpc/CREDITS.csv y assets/lpc/CREDITOS_LPC.txt).
##
## Cada skin se guarda en assets/lpc/skins/<nombre>.png con celdas de 128 px
## (el personaje de 64 px va centrado, asi caben los tajos de espada):
##   filas 0-3   walk   9 frames  (arriba, izquierda, abajo, derecha)
##   filas 4-7   slash  6 frames
##   fila  8     hurt   6 frames
##   filas 9-12  idle   2 frames
##   filas 13-16 sit    3 frames
##
## Ademas genera las 16 skins del heroe: heroe_a<armadura 0-3>_w<arma 0-3>.
##
##   Godot --headless --path <proyecto> --script res://tools/build_lpc_skins.gd [-- solo_nombre]

const LPC: String = "res://assets/lpc/"
const OUT: String = "res://assets/lpc/skins/"
const CELL: int = 128
const ANIMS: Array = [
	["walk", 0, 9, 4], ["slash", 4, 6, 4], ["hurt", 8, 6, 1], ["idle", 9, 2, 4], ["sit", 13, 3, 4],
]
const W: Color = Color.WHITE
const GOLD: Color = Color(1.35, 1.05, 0.38)
const IRON: Color = Color(0.82, 0.82, 0.86)
const EXCAL: Color = Color(1.3, 1.15, 0.62)

# Capas base reutilizables.
const MALE: Array = [["body/bodies/male/{a}.png", W]]
const FEMALE: Array = [["body/bodies/female/{a}.png", W]]

# Armas del heroe por nivel: [detras, delante, tajo detras, tajo delante].
const WEAPONS: Array = [
	["weapon/sword/arming/universal/bg/{a}/steel.png", "weapon/sword/arming/universal/fg/{a}/steel.png",
		"weapon/sword/arming/attack_slash/bg/steel.png", "weapon/sword/arming/attack_slash/fg/steel.png"],
	["weapon/sword/saber/universal_behind/{a}/saber.png", "weapon/sword/saber/{a}/saber.png",
		"weapon/sword/saber/attack_slash/behind/saber.png", "weapon/sword/saber/attack_slash/saber.png"],
	["weapon/sword/longsword/universal_behind/{a}/longsword.png", "weapon/sword/longsword/{a}/longsword.png",
		"weapon/sword/longsword/attack_slash/behind/longsword.png", "weapon/sword/longsword/attack_slash/longsword.png"],
	["weapon/sword/glowsword/universal_behind/{a}/blue.png", "weapon/sword/glowsword/{a}/blue.png",
		"weapon/sword/glowsword/attack_slash/behind/blue.png", "weapon/sword/glowsword/attack_slash/blue.png"],
]

var SKINS: Dictionary = {
	"aventurero": [
		["cape/solid/bg/{a}.png", Color(0.35, 0.55, 0.3)],
		["weapon/sword/arming/universal/bg/{a}/steel.png", W],
		["body/bodies/male/{a}.png", W],
		["legs/pants/male/{a}.png", Color(0.55, 0.42, 0.3)],
		["feet/boots/basic/male/{a}.png", Color(0.75, 0.55, 0.4)],
		["torso/armour/leather/male/{a}.png", W],
		["head/heads/human/male/{a}.png", W],
		["hair/messy1/adult/{a}.png", Color(0.55, 0.35, 0.2)],
		["cape/solid/fg/{a}.png", Color(0.35, 0.55, 0.3)],
		["weapon/sword/arming/universal/fg/{a}/steel.png", W],
	],
	"caballero_herido": [
		["body/bodies/male/{a}.png", W],
		["legs/armour/plate/male/{a}.png", Color(0.8, 0.78, 0.75)],
		["feet/armour/plate/male/{a}.png", Color(0.8, 0.78, 0.75)],
		["torso/armour/plate/male/{a}.png", Color(0.8, 0.78, 0.75)],
		["arms/armour/plate/male/{a}.png", Color(0.8, 0.78, 0.75)],
		["torso/bandage/male/{a}/white.png", Color(1, 0.92, 0.88)],
		["head/heads/human/male/{a}.png", Color(0.95, 0.88, 0.85)],
		["hat/helmet/barbuta/male/{a}.png", Color(0.75, 0.72, 0.7)],
	],
	"caballero_caido": [
		["body/bodies/male/{a}.png", W],
		["legs/armour/plate/male/{a}.png", Color(0.95, 0.75, 0.55)],
		["feet/armour/plate/male/{a}.png", Color(0.95, 0.75, 0.55)],
		["torso/armour/plate/male/{a}.png", Color(0.95, 0.75, 0.55)],
		["torso/bandage/male/{a}/white.png", Color(1, 0.85, 0.8)],
		["head/heads/human/male/{a}.png", Color(0.95, 0.88, 0.85)],
		["hair/messy1/adult/{a}.png", Color(0.3, 0.25, 0.2)],
	],
	"caballero_veterano": [
		["cape/tattered/bg/{a}.png", Color(0.7, 0.15, 0.15)],
		["body/bodies/male/{a}.png", W],
		["legs/armour/plate/male/{a}.png", Color(0.85, 0.85, 0.9)],
		["feet/armour/plate/male/{a}.png", Color(0.85, 0.85, 0.9)],
		["torso/armour/plate/male/{a}.png", Color(0.85, 0.85, 0.9)],
		["arms/armour/plate/male/{a}.png", Color(0.85, 0.85, 0.9)],
		["head/heads/human/male/{a}.png", W],
		["hat/helmet/greathelm/male/{a}.png", Color(0.85, 0.85, 0.9)],
		["cape/tattered/fg/{a}.png", Color(0.7, 0.15, 0.15)],
	],
	"bufon": [
		["body/bodies/male/{a}.png", W],
		["legs/formal_striped/male/{a}.png", Color(1, 0.85, 0.2)],
		["feet/slippers/male/{a}.png", Color(0.9, 0.2, 0.25)],
		["torso/clothes/longsleeve/formal_striped/male/{a}.png", Color(0.7, 0.35, 0.95)],
		["head/heads/human/male/{a}.png", W],
		["JESTER", W],
	],
	"misterioso": [
		["cape/tattered/bg/{a}.png", Color(0.35, 0.12, 0.5)],
		["body/bodies/male/{a}.png", Color(0.55, 0.5, 0.65)],
		["legs/pants/male/{a}.png", Color(0.18, 0.15, 0.22)],
		["feet/boots/basic/male/{a}.png", Color(0.2, 0.18, 0.25)],
		["torso/clothes/longsleeve/longsleeve/male/{a}.png", Color(0.2, 0.15, 0.3)],
		["head/heads/human/male/{a}.png", Color(0.35, 0.3, 0.45)],
		["hat/cloth/hood/adult/{a}.png", Color(0.22, 0.12, 0.32)],
		["cape/tattered/fg/{a}.png", Color(0.35, 0.12, 0.5)],
	],
	"esqueleto": [
		["weapon/sword/arming/universal/bg/{a}/steel.png", Color(0.8, 0.8, 0.8)],
		["body/bodies/skeleton/{a}.png", W],
		["head/heads/skeleton/adult/{a}.png", W],
		["weapon/sword/arming/universal/fg/{a}/steel.png", Color(0.8, 0.8, 0.8)],
	],
	"espectro": [
		["cape/tattered/bg/{a}.png", Color(0.3, 0.6, 0.8)],
		["body/bodies/skeleton/{a}.png", Color(0.6, 0.9, 1.1)],
		["head/heads/skeleton/adult/{a}.png", Color(0.6, 0.9, 1.1)],
		["hat/cloth/hood/adult/{a}.png", Color(0.25, 0.45, 0.6)],
		["cape/tattered/fg/{a}.png", Color(0.3, 0.6, 0.8)],
	],
	"guardia_oscuro": [
		["weapon/sword/arming/universal/bg/{a}/steel.png", W],
		["body/bodies/male/{a}.png", W],
		["legs/armour/plate/male/{a}.png", Color(0.4, 0.38, 0.45)],
		["feet/armour/plate/male/{a}.png", Color(0.4, 0.38, 0.45)],
		["torso/armour/plate/male/{a}.png", Color(0.4, 0.38, 0.45)],
		["arms/armour/plate/male/{a}.png", Color(0.4, 0.38, 0.45)],
		["head/heads/human/male/{a}.png", W],
		["hat/helmet/greathelm/male/{a}.png", Color(0.4, 0.38, 0.45)],
		["weapon/sword/arming/universal/fg/{a}/steel.png", W],
	],
	"capitan": [
		["cape/solid/bg/{a}.png", Color(0.55, 0.1, 0.12)],
		["weapon/sword/longsword/universal_behind/{a}/longsword.png", W],
		["body/bodies/male/{a}.png", W],
		["legs/armour/plate/male/{a}.png", Color(0.55, 0.5, 0.45)],
		["feet/armour/plate/male/{a}.png", Color(0.55, 0.5, 0.45)],
		["torso/armour/plate/male/{a}.png", Color(0.55, 0.5, 0.45)],
		["arms/armour/plate/male/{a}.png", Color(0.55, 0.5, 0.45)],
		["head/heads/human/male/{a}.png", W],
		["hat/helmet/barbuta/male/{a}.png", Color(0.55, 0.5, 0.45)],
		["cape/solid/fg/{a}.png", Color(0.55, 0.1, 0.12)],
		["weapon/sword/longsword/{a}/longsword.png", W],
	],
	"hechicero": [
		["body/bodies/male/{a}.png", W],
		["legs/pants/male/{a}.png", Color(0.25, 0.12, 0.35)],
		["feet/boots/basic/male/{a}.png", Color(0.3, 0.2, 0.3)],
		["torso/clothes/longsleeve/longsleeve/male/{a}.png", Color(0.45, 0.2, 0.7)],
		["neck/amulet/star/male/{a}/brass_red.png", W],
		["head/heads/human/male_elderly/{a}.png", Color(0.9, 0.85, 1)],
		["hair/long/adult/{a}.png", Color(0.85, 0.85, 0.9)],
		["hat/magic/wizard/base/adult/{a}.png", Color(0.6, 0.3, 0.9)],
	],
	"verdugo": [
		["body/bodies/male/{a}.png", W],
		["legs/pants/male/{a}.png", Color(0.25, 0.2, 0.18)],
		["feet/boots/basic/male/{a}.png", Color(0.3, 0.22, 0.18)],
		["torso/aprons/apron/male/{a}/leather.png", Color(0.6, 0.35, 0.3)],
		["head/heads/human/male/{a}.png", W],
		["hat/cloth/hood_sack/adult/{a}.png", Color(0.35, 0.3, 0.28)],
	],
	"carcelero": [
		["body/bodies/male/{a}.png", W],
		["legs/pants/male/{a}.png", Color(0.3, 0.28, 0.25)],
		["feet/boots/basic/male/{a}.png", Color(0.35, 0.28, 0.22)],
		["torso/armour/leather/male/{a}.png", Color(0.6, 0.5, 0.45)],
		["head/heads/human/male_elderly/{a}.png", W],
		["hat/helmet/kettle/adult/{a}.png", Color(0.6, 0.6, 0.62)],
	],
	"herrero": [
		["body/bodies/male/{a}.png", Color(0.95, 0.85, 0.78)],
		["legs/pants/male/{a}.png", Color(0.4, 0.32, 0.25)],
		["feet/boots/basic/male/{a}.png", Color(0.45, 0.3, 0.2)],
		["torso/aprons/apron/male/{a}/leather.png", W],
		["arms/bracers/male/{a}.png", Color(0.6, 0.45, 0.3)],
		["head/heads/human/male/{a}.png", Color(0.95, 0.85, 0.78)],
		["hair/balding/adult/{a}.png", Color(0.25, 0.18, 0.12)],
	],
	"tendero": [
		["body/bodies/male/{a}.png", W],
		["legs/pants/male/{a}.png", Color(0.3, 0.35, 0.55)],
		["feet/boots/basic/male/{a}.png", Color(0.5, 0.35, 0.25)],
		["torso/clothes/longsleeve/longsleeve/male/{a}.png", Color(0.95, 0.92, 0.85)],
		["torso/clothes/vest/male/{a}/brown.png", W],
		["head/heads/human/male/{a}.png", W],
		["hair/messy1/adult/{a}.png", Color(0.75, 0.6, 0.3)],
		["hat/cloth/leather_cap/feather/adult/{a}/green.png", W],
	],
	"cocinera": [
		["body/bodies/female/{a}.png", W],
		["legs/skirts/plain/thin/{a}.png", Color(0.6, 0.25, 0.2)],
		["feet/shoes/basic/thin/{a}.png", Color(0.4, 0.28, 0.2)],
		["torso/clothes/blouse_longsleeve/female/{a}/white.png", Color(0.95, 0.85, 0.7)],
		["torso/aprons/apron_full/female/{a}/white.png", W],
		["head/heads/human/female/{a}.png", W],
		["hair/bangs_bun/adult/{a}.png", Color(0.55, 0.3, 0.18)],
	],
	"bibliotecaria": [
		["body/bodies/female/{a}.png", W],
		["legs/skirts/plain/thin/{a}.png", Color(0.2, 0.25, 0.45)],
		["feet/shoes/basic/thin/{a}.png", Color(0.3, 0.2, 0.15)],
		["torso/clothes/blouse_longsleeve/female/{a}/white.png", Color(0.55, 0.65, 0.95)],
		["head/heads/human/female/{a}.png", W],
		["hair/bob/adult/{a}.png", Color(0.2, 0.15, 0.12)],
	],
	"sabia": [
		["cape/solid/bg/{a}.png", Color(0.2, 0.5, 0.45)],
		["body/bodies/female/{a}.png", W],
		["legs/skirts/plain/thin/{a}.png", Color(0.25, 0.45, 0.4)],
		["feet/shoes/basic/thin/{a}.png", Color(0.3, 0.25, 0.2)],
		["torso/clothes/blouse_longsleeve/female/{a}/white.png", Color(0.4, 0.75, 0.65)],
		["head/heads/human/female/{a}.png", W],
		["hair/long/adult/{a}.png", Color(0.95, 0.95, 0.95)],
		["cape/solid/fg/{a}.png", Color(0.2, 0.5, 0.45)],
	],
	"guia": [
		["body/bodies/male/{a}.png", W],
		["legs/pants/male/{a}.png", Color(0.4, 0.35, 0.3)],
		["feet/boots/basic/male/{a}.png", Color(0.5, 0.35, 0.25)],
		["torso/clothes/longsleeve/longsleeve/male/{a}.png", Color(0.4, 0.6, 0.35)],
		["head/heads/human/male/{a}.png", W],
		["hat/cloth/hood/adult/{a}.png", Color(0.35, 0.5, 0.3)],
	],
	"guardia_pueblo": [
		["body/bodies/male/{a}.png", W],
		["legs/pants/male/{a}.png", Color(0.35, 0.3, 0.25)],
		["feet/boots/basic/male/{a}.png", Color(0.45, 0.32, 0.22)],
		["torso/chainmail/male/{a}.png", IRON],
		["torso/jacket/tabard/male/{a}/blue.png", W],
		["head/heads/human/male/{a}.png", W],
		["hat/helmet/kettle/adult/{a}.png", IRON],
	],
	"bandido": [
		["body/bodies/male/{a}.png", W],
		["legs/pants/male/{a}.png", Color(0.25, 0.22, 0.2)],
		["feet/boots/basic/male/{a}.png", Color(0.3, 0.22, 0.16)],
		["torso/armour/leather/male/{a}.png", Color(0.55, 0.45, 0.4)],
		["head/heads/human/male/{a}.png", W],
		["hat/pirate/bandana/adult/{a}.png", Color(0.75, 0.15, 0.15)],
		["weapon/sword/arming/universal/fg/{a}/steel.png", Color(0.8, 0.8, 0.8)],
	],
	"bandido_desierto": [
		["body/bodies/male/{a}.png", Color(0.85, 0.7, 0.55)],
		["legs/pants/male/{a}.png", Color(0.75, 0.62, 0.45)],
		["feet/boots/basic/male/{a}.png", Color(0.55, 0.4, 0.3)],
		["torso/armour/leather/male/{a}.png", Color(0.85, 0.7, 0.5)],
		["head/heads/human/male/{a}.png", Color(0.85, 0.7, 0.55)],
		["hat/cloth/bandana2/adult/{a}.png", Color(0.9, 0.82, 0.6)],
		["weapon/sword/saber/{a}/saber.png", W],
	],
	"mercader_desierto": [
		["body/bodies/male/{a}.png", Color(0.85, 0.7, 0.55)],
		["legs/pants/male/{a}.png", Color(0.95, 0.9, 0.8)],
		["feet/slippers/male/{a}.png", Color(0.7, 0.3, 0.2)],
		["torso/clothes/longsleeve/longsleeve/male/{a}.png", Color(0.95, 0.85, 0.6)],
		["torso/clothes/vest/male/{a}/brown.png", Color(0.9, 0.35, 0.3)],
		["head/heads/human/male/{a}.png", Color(0.85, 0.7, 0.55)],
		["hat/cloth/bandana2/adult/{a}.png", Color(0.95, 0.95, 0.9)],
	],
	"nomada": [
		["cape/solid/bg/{a}.png", Color(0.85, 0.7, 0.45)],
		["body/bodies/male/{a}.png", Color(0.85, 0.7, 0.55)],
		["legs/pants/male/{a}.png", Color(0.6, 0.5, 0.35)],
		["feet/boots/basic/male/{a}.png", Color(0.5, 0.38, 0.25)],
		["torso/clothes/longsleeve/longsleeve/male/{a}.png", Color(0.8, 0.65, 0.45)],
		["head/heads/human/male/{a}.png", Color(0.85, 0.7, 0.55)],
		["hat/cloth/hood/adult/{a}.png", Color(0.85, 0.72, 0.5)],
		["cape/solid/fg/{a}.png", Color(0.85, 0.7, 0.45)],
	],
	"sabio": [
		["body/bodies/male/{a}.png", W],
		["legs/pants/male/{a}.png", Color(0.3, 0.35, 0.6)],
		["feet/slippers/male/{a}.png", Color(0.4, 0.3, 0.6)],
		["torso/clothes/longsleeve/longsleeve/male/{a}.png", Color(0.35, 0.4, 0.8)],
		["neck/amulet/star/male/{a}/brass_red.png", W],
		["head/heads/human/male_elderly/{a}.png", W],
		["hair/long/adult/{a}.png", Color(0.95, 0.95, 0.95)],
		["hat/magic/wizard/base/adult/{a}.png", Color(0.35, 0.4, 0.85)],
	],
	"momia": [
		["body/bodies/male/{a}.png", Color(0.8, 0.75, 0.62)],
		["legs/hose/male/{a}.png", Color(0.95, 0.9, 0.75)],
		["torso/bandage/male/{a}/white.png", Color(0.95, 0.9, 0.75)],
		["head/heads/zombie/adult/{a}.png", Color(0.95, 0.9, 0.75)],
		["hat/cloth/hood_sack/adult/{a}.png", Color(0.95, 0.9, 0.75)],
	],
}

var _cache: Dictionary = {}
var _used: Dictionary = {}


func _init() -> void:
	var only: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else ""
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	_add_hero_skins()
	for skin_name in SKINS.keys():
		if only != "" and not String(skin_name).begins_with(only):
			continue
		var sheet := Image.create(9 * CELL, 17 * CELL, false, Image.FORMAT_RGBA8)
		for anim in ANIMS:
			for layer in SKINS[skin_name]:
				_draw_layer(sheet, layer, anim)
		sheet.save_png(ProjectSettings.globalize_path(OUT + skin_name + ".png"))
		print("skin ", skin_name)
	_write_credits()
	quit()


## Heroe: 4 armaduras x 4 armas. La armadura 3 es dorada con alas (estilo
## Saint Seiya).
func _add_hero_skins() -> void:
	var armors: Array = [
		# 0: cuero y capa verde
		{"under": [["cape/solid/bg/{a}.png", Color(0.35, 0.55, 0.3)]],
		 "body": [["legs/pants/male/{a}.png", Color(0.55, 0.42, 0.3)],
			["feet/boots/basic/male/{a}.png", Color(0.75, 0.55, 0.4)],
			["torso/armour/leather/male/{a}.png", W]],
		 "head": [], "over": [["cape/solid/fg/{a}.png", Color(0.35, 0.55, 0.3)]]},
		# 1: malla de hierro
		{"under": [["cape/solid/bg/{a}.png", Color(0.3, 0.4, 0.65)]],
		 "body": [["legs/pants/male/{a}.png", Color(0.4, 0.35, 0.3)],
			["feet/boots/basic/male/{a}.png", Color(0.5, 0.4, 0.3)],
			["torso/chainmail/male/{a}.png", IRON],
			["arms/bracers/male/{a}.png", IRON]],
		 "head": [], "over": [["cape/solid/fg/{a}.png", Color(0.3, 0.4, 0.65)]]},
		# 2: placas de acero
		{"under": [["cape/solid/bg/{a}.png", Color(0.7, 0.15, 0.15)]],
		 "body": [["legs/armour/plate/male/{a}.png", Color(0.9, 0.92, 1.0)],
			["feet/armour/plate/male/{a}.png", Color(0.9, 0.92, 1.0)],
			["torso/armour/plate/male/{a}.png", Color(0.9, 0.92, 1.0)],
			["arms/armour/plate/male/{a}.png", Color(0.9, 0.92, 1.0)]],
		 "head": [["hat/helmet/barbuta/male/{a}.png", Color(0.9, 0.92, 1.0)]],
		 "over": [["cape/solid/fg/{a}.png", Color(0.7, 0.15, 0.15)]]},
		# 3: armadura dorada con alas
		{"under": [["body/wings/feathered/adult/bg/{a}/white.png", GOLD]],
		 "body": [["legs/armour/plate/male/{a}.png", GOLD],
			["feet/armour/plate/male/{a}.png", GOLD],
			["torso/armour/plate/male/{a}.png", GOLD],
			["arms/armour/plate/male/{a}.png", GOLD],
			["neck/amulet/star/male/{a}/brass_red.png", W]],
		 "head": [["hat/accessory/wings/bg/adult/{a}.png", GOLD],
			["hat/accessory/wings/fg/adult/{a}.png", GOLD]],
		 "over": [["body/wings/feathered/adult/fg/{a}/white.png", GOLD]]},
	]
	for a in range(4):
		# Sin arma: cuando en la mano lleva otro objeto (se dibuja aparte).
		var bare: Dictionary = armors[a]
		var nl: Array = []
		nl.append_array(bare["under"])
		nl.append(["body/bodies/male/{a}.png", W])
		nl.append_array(bare["body"])
		nl.append(["head/heads/human/male/{a}.png", W])
		if bare["head"].is_empty() or a == 3:
			nl.append(["hair/messy1/adult/{a}.png", Color(0.55, 0.35, 0.2)])
		nl.append_array(bare["head"])
		nl.append_array(bare["over"])
		SKINS["heroe_a%d_sin" % a] = nl
		# Con Excalibur: espada larga de luz dorada.
		var ex: Array = []
		ex.append_array(bare["under"])
		ex.append(["WEAPON", EXCAL, WEAPONS[2][0], WEAPONS[2][2]])
		for l2 in nl.slice(bare["under"].size()):
			ex.append(l2)
		ex.append(["WEAPON", EXCAL, WEAPONS[2][1], WEAPONS[2][3]])
		SKINS["heroe_a%d_exc" % a] = ex
		for w in range(4):
			var arm: Dictionary = armors[a]
			var wp: Array = WEAPONS[w]
			var layers: Array = []
			layers.append_array(arm["under"])
			layers.append(["WEAPON", W, wp[0], wp[2]])
			layers.append(["body/bodies/male/{a}.png", W])
			layers.append_array(arm["body"])
			layers.append(["head/heads/human/male/{a}.png", W])
			if arm["head"].is_empty() or a == 3:
				layers.append(["hair/messy1/adult/{a}.png", Color(0.55, 0.35, 0.2)])
			layers.append_array(arm["head"])
			layers.append_array(arm["over"])
			layers.append(["WEAPON", W, wp[1], wp[3]])
			SKINS["heroe_a%d_w%d" % [a, w]] = layers


func _load(rel: String) -> Image:
	if _cache.has(rel):
		return _cache[rel]
	var path: String = ProjectSettings.globalize_path(LPC + rel)
	var img: Image = null
	if FileAccess.file_exists(path):
		img = Image.load_from_file(path)
		img.convert(Image.FORMAT_RGBA8)
		_used[rel] = true
	_cache[rel] = img
	return img


## layer = [ruta, tinte] o ["WEAPON", tinte, ruta normal, ruta del tajo] o ["JESTER", ...]
## anim = [nombre, fila destino, frames, filas]
func _draw_layer(sheet: Image, layer: Array, anim: Array) -> void:
	var pattern: String = layer[0]
	var tint: Color = layer[1]
	var a: String = anim[0]
	if pattern == "JESTER":
		_draw_jester_hat(sheet, anim)
		return
	var src: Image = null
	if pattern == "WEAPON":
		if a == "slash":
			src = _load(String(layer[3]))
		else:
			pattern = layer[2]
	elif a == "slash" and pattern.begins_with("weapon/sword/arming/universal"):
		var side: String = "bg" if pattern.contains("/bg/") else "fg"
		src = _load("weapon/sword/arming/attack_slash/%s/steel.png" % side)
	if src == null and not (a == "slash" and layer[0] == "WEAPON"):
		src = _load(pattern.replace("{a}", a))
	if src == null and (a == "idle" or a == "sit"):
		# Capa sin esa animacion: se usa el primer frame de caminar.
		var walk: Image = _load(pattern.replace("{a}", "walk"))
		if walk == null:
			return
		var fs: int = walk.get_height() / 4
		src = Image.create(fs * int(anim[2]), fs * 4, false, Image.FORMAT_RGBA8)
		for r in range(4):
			for f in range(int(anim[2])):
				src.blit_rect(walk, Rect2i(0, r * fs, fs, fs), Vector2i(f * fs, r * fs))
	if src == null:
		return
	_blit(sheet, src, tint, anim, Rect2i())


func _blit(sheet: Image, src: Image, tint: Color, anim: Array, clip: Rect2i) -> void:
	var dst_row: int = anim[1]
	var frames: int = anim[2]
	var rows: int = anim[3]
	# Tamano de frame: las hojas de 4 direcciones tienen 4 filas.
	var frame: int = src.get_height() / rows
	if frame <= 0:
		return
	for r in range(rows):
		for f in range(frames):
			var sx: int = f * frame
			var sy: int = r * frame
			if sx + frame > src.get_width() or sy + frame > src.get_height():
				continue
			var off: int = (CELL - frame) / 2
			for y in range(frame):
				for x in range(frame):
					if clip.size != Vector2i.ZERO and not clip.has_point(Vector2i(x, y)):
						continue
					var c: Color = src.get_pixel(sx + x, sy + y)
					if c.a < 0.02:
						continue
					c = Color(minf(c.r * tint.r, 1.0), minf(c.g * tint.g, 1.0), minf(c.b * tint.b, 1.0), c.a)
					var dx: int = f * CELL + off + x
					var dy: int = (dst_row + r) * CELL + off + y
					if dx < 0 or dy < 0 or dx >= sheet.get_width() or dy >= sheet.get_height():
						continue
					sheet.set_pixel(dx, dy, sheet.get_pixel(dx, dy).blend(c))


## Gorro de bufon: gorro de elfo partido en rojo (izquierda) y amarillo (derecha).
func _draw_jester_hat(sheet: Image, anim: Array) -> void:
	var a: String = anim[0]
	var red: Image = _load("hat/holiday/elf/adult/%s/red.png" % a)
	var yellow: Image = _load("hat/holiday/elf/adult/%s/yellow.png" % a)
	if red == null or yellow == null:
		return
	_blit(sheet, red, Color.WHITE, anim, Rect2i(0, 0, 32, 64))
	_blit(sheet, yellow, Color.WHITE, anim, Rect2i(32, 0, 32, 64))


## Extrae de CREDITS.csv las lineas de los archivos usados.
func _write_credits() -> void:
	var csv := FileAccess.open(LPC + "CREDITS.csv", FileAccess.READ)
	var out := FileAccess.open(LPC + "CREDITOS_LPC.txt", FileAccess.WRITE)
	out.store_line("Sprites de personajes: Universal LPC Spritesheet Character Generator")
	out.store_line("https://github.com/LiberatedPixelCup/Universal-LPC-Spritesheet-Character-Generator")
	out.store_line("Licencias: CC-BY-SA 3.0 / GPL 3.0 / OGA-BY (ver cada linea). Autores por archivo:")
	out.store_line("")
	if csv == null:
		out.close()
		return
	var dirs: Dictionary = {}
	for rel in _used.keys():
		dirs[String(rel).get_base_dir()] = true
	while not csv.eof_reached():
		var line: String = csv.get_line().trim_prefix("\"")
		for d in dirs.keys():
			var key: String = String(d).split("/{")[0]
			if line.begins_with(key + "/") or line.begins_with(key + ","):
				out.store_line(line)
				break
	out.close()
