@tool
extends EditorPlugin
## Editor side of Kazakh Fonts: registers the KazakhFonts autoload and adds
## Project > Tools menu items to make the Kazakh theme the project default.

const AUTOLOAD_NAME := "KazakhFonts"
const AUTOLOAD_PATH := "res://addons/kazakh_fonts/kazakh_fonts.gd"
const THEME_PATH := "res://addons/kazakh_fonts/themes/kazakh_theme.tres"
const MENU_SET := "Kazakh Fonts: Use as project theme"
const MENU_UNSET := "Kazakh Fonts: Remove project theme"


func _enable_plugin() -> void:
	if not ProjectSettings.has_setting("autoload/" + AUTOLOAD_NAME):
		add_autoload_singleton(AUTOLOAD_NAME, AUTOLOAD_PATH)


func _disable_plugin() -> void:
	if ProjectSettings.has_setting("autoload/" + AUTOLOAD_NAME):
		remove_autoload_singleton(AUTOLOAD_NAME)


func _enter_tree() -> void:
	add_tool_menu_item(MENU_SET, use_as_project_theme)
	add_tool_menu_item(MENU_UNSET, remove_project_theme)


func _exit_tree() -> void:
	remove_tool_menu_item(MENU_SET)
	remove_tool_menu_item(MENU_UNSET)


## Sets Project Settings > GUI > Theme > Custom to the Kazakh theme.
func use_as_project_theme() -> void:
	ProjectSettings.set_setting("gui/theme/custom", THEME_PATH)
	ProjectSettings.save()
	print_rich("[color=green]Kazakh Fonts:[/color] project theme set to %s. Restart the running game to see it." % THEME_PATH)


## Clears the project theme if it is the Kazakh one.
func remove_project_theme() -> void:
	if str(ProjectSettings.get_setting("gui/theme/custom", "")) == THEME_PATH:
		ProjectSettings.set_setting("gui/theme/custom", "")
		ProjectSettings.save()
		print_rich("[color=yellow]Kazakh Fonts:[/color] project theme removed.")
