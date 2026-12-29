extends Resource
class_name PlayerMovementConfig

@export_group("Movimentação")
@export_range(0.5, 6.0, 0.1) var walk_speed: float = 3.0
@export_range(1.0, 12.0, 0.1) var run_speed: float = 6.5
@export_range(1.0, 16.0, 0.1) var sprint_speed: float = 9.5
@export_range(1.0, 40.0, 0.5) var ground_acceleration: float = 20.0
@export_range(1.0, 20.0, 0.5) var air_acceleration: float = 6.5
@export_range(0.0, 25.0, 0.5) var ground_friction: float = 14.0
@export_range(0.0, 1.0, 0.05) var air_control: float = 0.65
@export_range(1.0, 24.0, 0.5) var rotation_speed: float = 12.0

@export_group("Salto")
@export_range(3.0, 12.0, 0.1) var jump_velocity: float = 7.2
@export_range(0.0, 0.3, 0.01) var coyote_time: float = 0.12
@export_range(0.0, 0.3, 0.01) var jump_buffer_time: float = 0.14
@export_range(5.0, 35.0, 0.5) var gravity: float = 20.0
@export_range(0.2, 1.0, 0.02) var landing_recovery_duration: float = 0.54

@export_group("Slide")
@export_range(0.2, 2.0, 0.05) var slide_duration: float = 0.85
@export_range(0.0, 12.0, 0.25) var slide_friction: float = 3.0
@export_range(4.0, 28.0, 0.5) var slide_acceleration: float = 18.0
@export_range(0.1, 0.6, 0.05) var slide_acceleration_duration: float = 0.30
@export_range(1.0, 16.0, 0.25) var slide_entry_speed: float = 8.0

@export_group("Parkour automático")
@export_range(0.05, 0.25, 0.01) var auto_parkour_probe_interval: float = 0.10
@export_range(1.0, 7.0, 0.25) var auto_parkour_min_speed: float = 3.0
@export_range(2.0, 9.0, 0.25) var auto_gap_jump_min_speed: float = 5.0

@export_group("Traversal")
@export_range(0.2, 1.5, 0.05) var vault_max_height: float = 1.2
@export_range(0.5, 2.5, 0.05) var mantle_max_height: float = 2.0
@export_range(0.1, 1.5, 0.05) var traversal_duration: float = 0.45
@export_range(0.1, 2.0, 0.05) var wall_run_duration: float = 1.0
@export_range(1.0, 5.0, 0.1) var wall_run_launch_velocity: float = 3.4
@export_range(1.0, 8.0, 0.25) var wall_jump_push: float = 4.0
@export_range(0.1, 0.6, 0.02) var blocked_reaction_duration: float = 0.28

@export_group("Câmera")
@export_range(0.0005, 0.01, 0.0001) var mouse_sensitivity: float = 0.0025
@export_range(0.5, 1.5, 0.05) var sprint_fov_add: float = 8.0
@export_range(1.0, 30.0, 0.5) var visual_smoothing: float = 14.0
