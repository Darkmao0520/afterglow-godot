extends CanvasLayer

const GAME_SCENE := "res://main.tscn"

@onready var status: Label = $Screen/Status
@onready var progress: ProgressBar = $Screen/Progress
@onready var retry: Button = $Screen/Retry

func _ready() -> void:
	retry.pressed.connect(load_game)
	load_game.call_deferred()

func load_game() -> void:
	retry.hide()
	progress.value = 0.0
	status.text = "Loading Afterglow…"
	if ResourceLoader.load_threaded_request(GAME_SCENE, "PackedScene") != OK:
		show_load_error()
		return

	# Give the branded screen a frame before collecting the game and its dependencies.
	await get_tree().process_frame
	var loading_progress: Array = []
	var state := ResourceLoader.load_threaded_get_status(GAME_SCENE, loading_progress)
	while state == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		if not loading_progress.is_empty():
			progress.value = float(loading_progress[0]) * 85.0
		await get_tree().process_frame
		state = ResourceLoader.load_threaded_get_status(GAME_SCENE, loading_progress)

	if state != ResourceLoader.THREAD_LOAD_LOADED:
		show_load_error()
		return
	var scene := ResourceLoader.load_threaded_get(GAME_SCENE) as PackedScene
	if scene == null:
		show_load_error()
		return

	status.text = "Preparing screens…"
	progress.value = 90
	var game := scene.instantiate()
	get_tree().root.add_child(game)
	await game.prepare_navigation()
	progress.value = 100
	get_tree().current_scene = game
	queue_free()

func show_load_error() -> void:
	status.text = "Couldn’t load Afterglow."
	retry.show()
