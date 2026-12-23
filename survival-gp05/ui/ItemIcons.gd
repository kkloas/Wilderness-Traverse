extends RefCounted

# Silhouettes in the original 512 px icon coordinates. Cut only the old studio
# backdrop and shadow, keeping white packaging, metal, cords and plastic wrap.
const OUTLINES:={
	"camp_chair":"""
		<path d="M78 230 Q80 222 122 189 Q155 161 209 57 Q217 43 251 48 Q330 61 418 64 Q439 66 427 111 L346 263 L305 293 L257 292 Q166 281 100 257 Q80 250 78 230Z"/>
		<path fill="none" stroke="black" stroke-width="7" stroke-linecap="round"
			d="M108 264L288 457 M120 264L229 349 M118 410L184 285 M118 411L285 295
			M229 290V354 M229 354L383 250 M290 456L382 251 M302 294L386 388
			M387 386L389 245 M361 246L394 245 M275 299L310 297 M103 264L120 266"/>
		<path d="M383 245L402 157L407 149L390 247Z M107 404H132L131 417H108Z M277 448L299 446L301 462L277 461Z M371 381H392V392H372Z M219 352L237 347L241 358Q231 363 219 358Z"/>
	""",
	"cheap_power_bank":"""
		<path d="M48 254 Q50 244 62 234 L260 75 Q272 67 289 73 L387 115 Q405 125 405 140 L405 179 Q405 185 396 192 L202 361 Q189 374 171 366 L61 311 Q47 303 47 285Z"/>
		<path fill-rule="evenodd" d="M265 376L321 324L333 328L349 315L352 306L365 306Q395 240 427 241Q456 242 453 268Q452 292 389 327L376 355L369 358L356 417L336 410L337 404Q294 429 274 390L265 385Z
			M383 304Q412 246 442 269Q444 278 383 304Z M305 399L342 366L336 389Q321 401 305 399Z M345 337L364 318L368 320L356 348L346 353Z"/>
	""",
	"cut_toothbrush":"""
		<path d="M47 395L182 287Q237 226 268 218Q325 196 355 156L364 137L364 116L423 67Q447 57 446 73L449 113L396 165L376 171L291 245Q290 262 270 279L84 430Q57 423 47 395Z"/>
	""",
	"fake_shell":"""
		<path d="M54 333Q75 248 112 208Q164 160 202 143Q228 135 266 135Q267 75 302 54Q319 40 356 54Q397 71 362 163Q403 182 420 226Q447 291 441 335Q426 382 392 435L350 411L380 316L371 295L312 447Q223 455 104 375L161 251L130 282L96 345Z"/>
	""",
	"folding_umbrella":"""
		<path d="M48 317L293 114Q305 105 316 112L336 116L383 74Q394 65 410 77Q429 92 426 118L375 159L382 196L129 418Q114 425 56 372Q47 361 48 317Z"/>
		<path fill="none" stroke="black" stroke-width="6" d="M426 121C461 176 468 232 439 233C395 232 448 171 426 131"/>
	""",
	"instant_sausage_out":"""
		<path d="M48 388Q39 338 85 304L304 131Q340 112 367 136L457 58Q464 58 464 67L378 145Q400 191 355 237Q229 372 129 414Q80 436 48 388Z"/>
	""",
	"pocket_camera":"""
		<path d="M68 108Q67 96 84 94Q84 71 123 80L136 94Q169 82 196 100L212 95L235 104L255 108L273 106L368 130L373 140L376 199L391 211L389 270L375 267L372 301L339 332L245 313Q218 353 161 332Q128 318 116 283Q71 279 71 260Z"/>
		<path fill-rule="evenodd" d="M372 192Q393 202 403 239C490 295 440 366 374 406C324 438 260 424 259 402L259 368C263 319 409 341 410 279L388 271Z
			M272 381Q301 405 371 381Q438 347 440 313L419 286C421 341 386 352 341 358C306 363 284 369 272 381Z"/>
		<path fill="none" stroke="black" stroke-width="6" d="M70 120Q35 144 69 172"/>
	""",
	"toothpaste":"""
		<path d="M47 332L95 289L112 268Q245 150 324 65L447 145L435 161L183 360L120 406Q106 416 79 389Q45 358 47 332Z"/>
	""",
	"watermelon":"""
		<path d="M48 240C38 157 136 67 261 55C376 44 449 93 447 197C462 297 379 411 266 418C152 423 67 328 48 240Z"/>
	"""
}

static func texture(id:String)->Texture2D:
	var original:Texture2D=load("res://art/"+id+".png")
	var source:=original.get_image()
	if not source or source.is_empty():return original
	if OUTLINES.has(id) and source.get_size()==Vector2i(512,512):
		var mask:=Image.new()
		var svg:='<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512">'+str(OUTLINES[id])+'</svg>'
		if mask.load_svg_from_string(svg)==OK:
			var visible:=Image.create(512,512,false,Image.FORMAT_RGBA8)
			source.convert(Image.FORMAT_RGBA8)
			visible.blit_rect_mask(source,mask,Rect2i(0,0,512,512),Vector2i.ZERO)
			visible.fix_alpha_edges()
			source=visible
	# Field caches the texture on first draw. Its largest slot is 172 reference px.
	source.shrink_x2()
	source.generate_mipmaps()
	return ImageTexture.create_from_image(source)
