extends RefCounted

static var cache = {}
static func product(id):
	if cache.has(id): return cache[id]
	var paper = "fff0cf"
	var art = ""
	match id:
		"wall":
			art = "<path fill=\"#99553c\" d=\"M21 38L88 16L108 25V94L42 115L21 103Z\"/><path fill=\"#e6a37c\" d=\"M21 38L88 16L108 25L42 49Z\"/><path fill=\"#f4c493\" d=\"M21 38L42 49V115L21 103Z\"/>"
			for j in range(4):
				art += "<path transform=\"translate(0 %d)\" fill=\"#cf7146\" d=\"M44 50L106 29V42L44 63Z\"/>" % (16 * j)
			art += "<path d=\"M64 43V57M88 51V65M64 75V89M88 83V97M23 57L40 66M23 73L40 82M23 89L40 98\" stroke=\"#99553c\" stroke-width=\"3\"/>"
		"door":
			paper = "f6e5d7"
			art = "<path fill=\"#603c34\" d=\"M29 111V19L90 10L100 16V112H88V26L40 32V111Z\"/><path fill=\"#ab633c\" d=\"M36 112V26L92 18V111Z\"/><path d=\"M44 34L83 29V66H44ZM44 77H83V102H44Z\" fill=\"#d98a51\" stroke=\"#844528\" stroke-width=\"3\"/><path d=\"M39 28L39 111\" stroke=\"#ffd69e\" stroke-width=\"3\"/><circle cx=\"82\" cy=\"72\" r=\"5\" fill=\"#fed473\"/><path d=\"M82 72H69\" stroke=\"#ffe4a9\" stroke-width=\"4\"/>"
		"window":
			paper = "d9f0f9"
			art = "<rect x=\"18\" y=\"21\" width=\"94\" height=\"88\" rx=\"4\" fill=\"#427294\"/><rect x=\"15\" y=\"17\" width=\"94\" height=\"88\" rx=\"3\" fill=\"#fffef7\"/><path fill=\"#69b8dc\" d=\"M22 24H102V98H22Z\"/><path fill=\"#b9edf8\" d=\"M22 71L69 24H42L22 44ZM43 98L102 39V28L32 98ZM102 58L62 98H79L102 75Z\"/><path d=\"M62 19V104M18 50H105M12 106H115\" fill=\"none\" stroke=\"#fffef7\" stroke-width=\"7\"/><path d=\"M69 65V78\" stroke=\"#386986\" stroke-width=\"3\"/>"
		"paint":
			paper = "def3e6"
			art = "<path d=\"M28 28H82V96Q67 103 110 99L86 114H28Z\" fill=\"#429780\"/><path d=\"M28 28H82V96H28Z\" fill=\"#74bca2\"/>"
			for x in [40, 66]:
				for y in [44, 66, 88]:
					art += "<path transform=\"translate(%d %d)\" d=\"M0 6Q-14 3 -9 -6Q0 -5 0 6Q2 -6 10 -7Q13 2 0 6\" fill=\"#fff1bd\"/>" % [x, y]
			art += "<rect x=\"23\" y=\"17\" width=\"61\" height=\"19\" rx=\"9\" fill=\"#276857\"/><circle cx=\"82\" cy=\"26\" r=\"10\" fill=\"#fffbe2\"/><circle cx=\"82\" cy=\"26\" r=\"5\" fill=\"#785449\"/><path fill=\"#f0bf75\" d=\"M28 95H91V114H28Q12 105 28 95\"/><circle cx=\"91\" cy=\"104\" r=\"10\" fill=\"#fff3cf\"/><circle cx=\"91\" cy=\"104\" r=\"5\" fill=\"#704634\"/>"
		"wood":
			for j in range(3):
				art += "<g transform=\"translate(%d %d)\"><path d=\"M8 72L67 18L88 27V35L30 90L8 80Z\" fill=\"#865236\"/><path d=\"M8 72L67 18L88 27L30 81Z\" fill=\"#%s\"/><path d=\"M24 72L61 38M44 63Q59 45 78 28\" stroke=\"#b2703e\" fill=\"none\" stroke-width=\"2\"/></g>" % [j * 16, j * 12, ["d69858", "f1bd78", "dda362"][j]]
		"tile":
			paper = "dfe9fa"
			art = "<path d=\"M9 64L64 22L119 64V75L64 114L9 75Z\" fill=\"#305275\"/>"
			for j in range(2):
				for k in range(2):
					art += "<g transform=\"translate(%d %d)\"><path fill=\"#%s\" d=\"M0 -19L26 0L0 19L-26 0Z\" stroke=\"white\" stroke-width=\"2\"/><path fill=\"#c3ebef\" d=\"M0 -13L6 -4L16 0L6 4L0 13L-6 4L-16 0L-6 -4Z\"/></g>" % [64 + 27 * (j - k), 40 + 20 * (j + k), "2585a5" if j == k else "476396"]
		"color":
			paper = "fbe5dc"
			art = "<path d=\"M23 46L28 100Q58 118 90 100L95 46Z\" fill=\"#52697a\"/><path d=\"M26 55Q58 70 92 55L89 94Q54 109 29 94Z\" fill=\"#ea7353\"/><ellipse cx=\"59\" cy=\"46\" rx=\"37\" ry=\"13\" fill=\"#fffdf1\"/><ellipse cx=\"59\" cy=\"46\" rx=\"31\" ry=\"9\" fill=\"#cb4e3b\"/><path d=\"M37 51V70Q43 77 47 70L49 53Z\" fill=\"#cc4c39\"/><g transform=\"rotate(28 87 48)\"><rect x=\"81\" y=\"10\" width=\"12\" height=\"57\" rx=\"6\" fill=\"#734633\"/><rect x=\"72\" y=\"51\" width=\"30\" height=\"14\" fill=\"#b3c3ca\"/><path d=\"M72 65H102L105 92H69Z\" fill=\"#f2cc91\"/><path d=\"M70 82L83 85L104 79L105 92H69Z\" fill=\"#eb543e\"/></g>"
	var source = "<svg width=\"128\" height=\"128\" xmlns=\"http://www.w3.org/2000/svg\"><rect width=\"128\" height=\"128\" rx=\"24\" fill=\"#" + paper + "\"/><ellipse cx=\"65\" cy=\"108\" rx=\"46\" ry=\"8\" fill=\"#384059\" opacity=\".16\"/>" + art + "</svg>"
	var picture = Image.new()
	if picture.load_svg_from_string(source, 2.0) != OK: return null
	picture.generate_mipmaps()
	cache[id] = ImageTexture.create_from_image(picture)
	return cache[id]
