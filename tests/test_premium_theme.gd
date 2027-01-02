extends RefCounted
## The premium palette is an exact contract, not a screenshot interpretation.

static func run(check: Callable) -> void:
	var old_mode: float = UiTheme.dark_blend
	var old_frost: bool = UiTheme.frosted_enabled
	var old_colour_blind: bool = UiTheme.colour_blind
	UiTheme.set_colour_blind(false)
	for dark: bool in [false, true]:
		UiTheme.set_dark_mode(dark)
		var expected_panel: Color = Color("#0A1220") if dark else Color("#F6F4EF")
		var expected_popup: Color = Color("#0A1220") if dark else Color("#F6F4EF")
		var expected_accent: Color = Color("#28C3D4") if dark else Color("#0B7C89")
		var theme: Theme = UiTheme.get_theme()
		check.call(UiTheme.PANEL.is_equal_approx(expected_panel) and UiTheme.WINDOW_BG.is_equal_approx(expected_popup) and UiTheme.ACCENT.is_equal_approx(expected_accent), "Exact premium surfaces and accent; dark=%s" % dark)
		check.call(UiTheme.TEXT == (Color("#FFFFFF") if dark else Color("#0A1220")) and UiTheme.MUTED == (Color("#9FB0C8") if dark else Color("#4E5B73")), "Exact primary and secondary text; dark=%s" % dark)
		check.call(UiTheme.GOOD == (Color("#34D399") if dark else Color("#059669")) and UiTheme.WARN == Color("#D97706"), "Income and warning colours; dark=%s" % dark)
		for frost: bool in [false, true]:
			UiTheme.set_frosted_panels(frost)
			var panel: StyleBoxFlat = UiTheme.dock_box()
			var popup: StyleBoxFlat = UiTheme.window_box()
			check.call(panel.bg_color.is_equal_approx(Color(expected_panel, 0.96)) and popup.bg_color.is_equal_approx(Color(expected_popup, 0.97)), "Panel and popup opacity persists even without blur")
			check.call(panel.corner_radius_top_left == 4 and panel.corner_radius_top_right == 24 and popup.corner_radius_top_left == 4 and popup.corner_radius_bottom_left == 24 and panel.border_width_left == 0 and popup.border_width_left == 0, "Wheel look panel corners and no outline")
		var primary: StyleBoxFlat = theme.get_stylebox("normal", "PremiumPrimary")
		var hovered: StyleBoxFlat = theme.get_stylebox("hover", "PremiumPrimary")
		var pressed: StyleBoxFlat = theme.get_stylebox("pressed", "PremiumPrimary")
		check.call(primary.bg_color.is_equal_approx(expected_accent) and primary.corner_radius_top_left == 8 and primary.border_width_left == 0, "Main button exact normal state")
		check.call(hovered.bg_color.is_equal_approx(expected_accent.lerp(Color.WHITE, 0.18)) and pressed.bg_color.is_equal_approx(expected_accent.lerp(Color("#04212A") if dark else Color.WHITE, 0.22)) and pressed.shadow_size == 0, "Main button hover and pressed states")
		check.call(theme.get_color("font_disabled_color", "PremiumPrimary") == (Color("#687482") if dark else Color("#85909D")), "Main button off text")
		check.call(UiTheme.FONT.resource_path.ends_with("Barlow-Medium.woff2") and UiTheme.FONT_MEDIUM.resource_path.ends_with("Barlow-Medium.woff2") and UiTheme.FONT_BOLD.resource_path.ends_with("Barlow-Bold.woff2"), "Approved family and weights (Barlow)")
		check.call((UiTheme.FONT_NUMBERS as FontVariation).opentype_features["tnum"] == 1 and (UiTheme.FONT_NUMBERS as FontVariation).base_font.resource_path.ends_with("Barlow-Medium.woff2"), "Top-bar font uses tabular figures")
	for resolution: Vector2 in [Vector2(1366, 768), Vector2(1920, 1080)]:
		var metrics: Dictionary = UiTheme.premium_metrics(resolution)
		var compact: bool = resolution.x == 1366
		check.call(metrics["title"] == (24 if compact else 28) and metrics["panel_title"] == (18 if compact else 20) and metrics["section"] == (14 if compact else 15), "Responsive typography at %s" % resolution)
		check.call(metrics["top_height"] == (40 if compact else 44) and metrics["rail_width"] == (48 if compact else 52) and metrics["drawer_width"] == (236 if compact else 260), "Responsive bar, rail and drawer at %s" % resolution)
		check.call(metrics["outer"] == (12 if compact else 16) and metrics["padding"] == (16 if compact else 20) and metrics["row_gap"] == 12 and metrics["icon_gap"] == 8, "Responsive spacing at %s" % resolution)
		var fit: float = minf(resolution.x / 1280.0, resolution.y / 720.0)
		check.call(is_equal_approx(fit * GameSettings.interface_content_scale(resolution, 100), 1.0), "Medium uses real screen pixels at %s" % resolution)
	var settings: GameSettings = GameSettings.new()
	var path: String = "user://test_premium_appearance.json"
	for mode: String in ["dark", "light"]:
		settings.menu_colours = mode
		settings.save_to_file(path)
		var loaded: GameSettings = GameSettings.new()
		loaded.load_from_file(path)
		check.call(loaded.menu_colours == mode, "Appearance survives restart: " + mode)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	UiTheme.set_dark_blend(old_mode)
	UiTheme.set_frosted_panels(old_frost)
	UiTheme.set_colour_blind(old_colour_blind)
