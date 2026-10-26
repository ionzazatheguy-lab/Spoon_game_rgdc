# Menus, settings, pause, slideshow, audio, ending + credits

Drop the folders from this zip into your project root (merge `autoload/`, `scenes/`, `systems/`, `config/`).
Nothing in it overwrites your existing files. Then do the 4 steps below.

## 1. Register the autoloads (Project > Project Settings > Globals > Autoload)
Add these four, in this order, below your existing UpgradeManager:

| Name            | Path                              |
|-----------------|-----------------------------------|
| EventBus        | res://autoload/event_bus.gd       |
| AudioManager    | res://autoload/audio_manager.gd   |
| SettingsManager | res://autoload/settings_manager.gd|
| GameFlow        | res://autoload/game_flow.gd       |

## 2. Make the game start with the intro
Project Settings > Application > Run > Main Scene = `res://scenes/menus/intro_slideshow.tscn`

Flow: intro slideshow -> main menu -> game -> (GameFlow.end_game()) ending slideshow -> credits -> main menu.

## 3. Two small edits to your existing scripts

### upgrade_manager.gd  (right under `has_save()`)
```gdscript
## Wipes the save file (New Game).
func delete_save() -> void:
	if has_save():
		DirAccess.remove_absolute(SAVE_PATH)


## Forgets everything earned so far, so a new run starts from zero.
func reset_progress() -> void:
	resources = { "sugar": 0 }
	unlocked_upgrade_ids.clear()
	resources_changed.emit()
```

### game_scene.gd  (top of `_ready()`)
```gdscript
	add_child(preload("res://scenes/menus/pause_menu.tscn").instantiate())   # Esc = pause menu
	AudioManager.play_music("game")
```

## 4. Make the dialogue blip obey the SFX volume slider
In dialogue.gd `_ready()`:  `audio_stream_player.bus = "SFX"`

## Using it
- Sounds:   `AudioManager.play("dash")`, `AudioManager.play("catch")`, ... (list at the top of audio_manager.gd).
  Put files in `res://assets/audio/sfx/` named `dash_1.wav`, `dash_2.wav`, ... and one is picked at random with a little pitch change.
  Music: `res://assets/audio/music/menu.ogg`, `game.ogg`, `ending.ogg`. Missing files are skipped silently.
- Ending: call `GameFlow.end_game()` when the player wins (e.g. when sugar reaches a goal).
- Credits: edit `res://config/credits/credits_config.tres`.
- Slides: open `intro_slideshow.tscn` / `ending_slideshow.tscn`, drag pictures into `Slides`, text into `Captions`.
- Title art: open `main_menu.tscn`, drag your pictures into `Background` / `Logo`.
- Look of all menus: `scenes/menus/ui_style.gd` (colours, sizes, optional font at res://assets/fonts/menu_font.ttf).
