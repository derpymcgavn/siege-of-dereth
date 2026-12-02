extends RefCounted

const FILE := "user://graphics.cfg"
const SECTION := "graphics"
const DEFAULT_WINDOW := Vector2i(2560, 1440)
const MIN_WINDOW := Vector2i(1024, 640)
const WINDOW_SIZES := [
	Vector2i(1024, 640), Vector2i(1280, 720), Vector2i(1366, 768), Vector2i(1600, 900),
	Vector2i(1600, 1000), Vector2i(1920, 1080), Vector2i(1920, 1200),
	Vector2i(2560, 1440), Vector2i(3440, 1440), Vector2i(3840, 2160),
]
const RENDER_SCALES := [50, 75, 100, 125, 150]
const REFLECTION_SCALES := [0, 50, 100]
const MSAA_MODES := [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X]
const MAX_RENDER_SIZE := Vector2(5760, 3240)

var values := defaults()

static func uses_forward_plus() -> bool:
	return RenderingServer.get_current_rendering_method() == "forward_plus"

static func defaults() -> Dictionary:
	var forward := uses_forward_plus()
	var browser := OS.has_feature("web")
	return {
		"fullscreen": false, "window_size": Vector2i.ZERO,
		"render_scale": 75 if browser else (125 if forward else 100),
		"msaa": Viewport.MSAA_DISABLED if browser else (Viewport.MSAA_4X if forward else Viewport.MSAA_2X),
		"reflections": 50, "ray_tracing": true,
	}

func restore(path := FILE) -> bool:
	var config := ConfigFile.new()
	if config.load(path) != OK: return false
	var fallback := defaults()
	for key: String in fallback:
		fallback[key] = config.get_value(SECTION, key, fallback[key])
	values = validate(fallback)
	return true

func save(candidate: Dictionary, path := FILE) -> Error:
	var checked := validate(candidate)
	var config := ConfigFile.new()
	for key: String in checked:
		config.set_value(SECTION, key, checked[key])
	var result := config.save(path)
	if result == OK: values = checked
	return result

static func validate(candidate: Dictionary) -> Dictionary:
	var checked := defaults()
	if candidate.get("fullscreen") is bool: checked.fullscreen = candidate.fullscreen
	if candidate.get("window_size") in WINDOW_SIZES: checked.window_size = candidate.window_size
	if candidate.get("render_scale") in RENDER_SCALES: checked.render_scale = int(candidate.render_scale)
	if candidate.get("msaa") in MSAA_MODES: checked.msaa = int(candidate.msaa)
	if candidate.get("reflections") in REFLECTION_SCALES: checked.reflections = int(candidate.reflections)
	if candidate.get("ray_tracing") is bool: checked.ray_tracing = candidate.ray_tracing
	return checked

static func usable_area(window: Window) -> Rect2i:
	return DisplayServer.screen_get_usable_rect(window.current_screen)

static func window_limits(area: Rect2i) -> Vector2i:
	return area.size - Vector2i(24, 48)

static func fits(size: Vector2i, limit: Vector2i) -> bool:
	return size.x <= limit.x and size.y <= limit.y

static func needs_fit(window: Window) -> bool:
	if OS.has_feature("web") or DisplayServer.get_name() == "headless" or window.is_embedded() or window.mode != Window.MODE_WINDOWED: return false
	var work_area := usable_area(window)
	return work_area.size != Vector2i.ZERO and not fits(window.size, window_limits(work_area))

func apply_window(window: Window) -> void:
	if OS.has_feature("web") or DisplayServer.get_name() == "headless" or window.is_embedded(): return
	var work_area := usable_area(window)
	if work_area.size == Vector2i.ZERO: return
	if values.fullscreen:
		window.mode = Window.MODE_FULLSCREEN
		return
	window.mode = Window.MODE_WINDOWED
	var limit := window_limits(work_area)
	var desired: Vector2i = values.window_size
	if desired == Vector2i.ZERO or not fits(desired, limit):
		var scale := minf(1.0, minf(float(limit.x) / DEFAULT_WINDOW.x, float(limit.y) / DEFAULT_WINDOW.y))
		desired = Vector2i(Vector2(DEFAULT_WINDOW) * scale)
	window.size = desired.max(window.min_size.min(limit))
	window.position = work_area.position + (work_area.size - window.size) / 2

static func render_size(area: Vector2, percent: int, maximum := MAX_RENDER_SIZE) -> Vector2i:
	var pixels := area * (percent / 100.0)
	var fit := minf(1.0, minf(maximum.x / maxf(pixels.x, 1.0), maximum.y / maxf(pixels.y, 1.0)))
	return Vector2i((pixels * fit).round()).max(Vector2i(64, 64))
