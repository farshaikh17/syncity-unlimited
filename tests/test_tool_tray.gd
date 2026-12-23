class_name TestToolTray
extends RefCounted
## Build cards must never run off the sides of the screen.


static func run(assert_fn: Callable) -> void:
	var step: float = BottomToolbar.CARD_SIZE.x + BottomToolbar.CARD_GAP
	var ok: bool = true
	for width: float in [1280.0, 1366.0, 1600.0, 1920.0]:
		for count: int in range(1, 25):
			var cols: int = BottomToolbar.columns_for(count, width)
			if cols < 1 or cols * step - BottomToolbar.CARD_GAP > width - 40.0:
				ok = false
	assert_fn.call(ok, "Tray: cards in a row always fit on screens from 1280 to 1920 wide")
	assert_fn.call(BottomToolbar.columns_for(3, 1280.0) == 3, "Tray: a few cards stay in one row")
	assert_fn.call(BottomToolbar.columns_for(15, 1280.0) == 5 and BottomToolbar.columns_for(15, 1920.0) == 8, "Tray: 15 road cards wrap to 5 columns at 1280 and 8 at 1920")
