extends T
func test_original_font_and_sprites_load() -> void:
	ok(UI.font() != null and UI.font() != ThemeDB.fallback_font, "original VoodooBlockJam font loaded")
	for n in ["Icon_Skull_0", "fill_bar_fill", "fill_bar_outline", "ic_play_fill", "crown_gold", "arrow_player", "icon_coin_header", "icon_characters", "Home_Background", "Star_4"]:
		var t := UI.tex(n)
		ok(t != null and t.get_width() > 0, n + " loads")
		ok(t.get_image().has_mipmaps(), n + " has mipmaps")
func test_bar_style_and_fraction() -> void:
	var s := UI.bar_style("fill_bar_fill", Color.RED)
	ok(s.texture != null and s.modulate_color == Color.RED, "style box tinted")
	var r := Rect2(0, 0, 100, 20)
	near(UI.fraction_rect(r, 0.5).size.x, 50.0, 1e-9, "half bar")
	near(UI.fraction_rect(r, 0.0).size.x, 20.0, 1e-9, "empty bar keeps one cap width")
	near(UI.fraction_rect(r, 2.0).size.x, 100.0, 1e-9, "clamped")
