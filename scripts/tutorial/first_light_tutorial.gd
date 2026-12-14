extends RefCounted

signal changed

enum Step { WELCOME, FIRST_ARROW, ARROW_DIRECTION, GRID_TOGGLE, BLOCKING_EXPLANATION, FINAL_ARROW, COMPLETED }

const MESSAGES = [
	"Welcome to AfterGlow Escapes! Your journey among the stars begins here.",
	"Tap the glowing arrow to release it into space.",
	"Each arrow escapes in the direction its arrowhead points.",
	"Need a guide? Tap the grid button to show or hide the grid lines.",
	"Always check the escape path. Other arrows can block your way!",
	"Clear all the arrows to complete the level.",
	"Every escape creates a new light. Your journey has just begun!",
]

var step := Step.WELCOME
var final_arrow := 2

func target_arrow() -> int:
	match step:
		Step.FIRST_ARROW: return 0
		Step.ARROW_DIRECTION: return 1
		Step.FINAL_ARROW: return final_arrow
	return -1

func advance_prompt() -> void:
	match step:
		Step.WELCOME: advance_to(Step.FIRST_ARROW)
		Step.BLOCKING_EXPLANATION: advance_to(Step.FINAL_ARROW)

func grid_toggled() -> void:
	if step == Step.GRID_TOGGLE:
		advance_to(Step.BLOCKING_EXPLANATION)

func arrow_escaped(index: int, board_cleared: bool) -> void:
	if index < 0 or index != target_arrow():
		return
	match step:
		Step.FIRST_ARROW: advance_to(Step.ARROW_DIRECTION)
		Step.ARROW_DIRECTION: advance_to(Step.GRID_TOGGLE)
		Step.FINAL_ARROW:
			if board_cleared:
				advance_to(Step.COMPLETED)
			else:
				final_arrow += 1
				changed.emit()

func advance_to(next: Step) -> void:
	step = next
	changed.emit()
