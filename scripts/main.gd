extends Node3D
## Root game scene controller connecting SimWorld, views, tools, and UI.

var sim_world: SimWorld
@onready var map_view: MapView = $MapView
@onready var road_mesh_builder: RoadMeshBuilder = $RoadMeshBuilder
@onready var zone_overlay: ZoneOverlay = $ZoneOverlay
@onready var building_view: BuildingView = $BuildingView
@onready var camera_rig: CameraRig = $CameraRig
@onready var tool_controller: ToolController = $ToolController
@onready var toolbar: BottomToolbar = $BottomToolbar


func _ready() -> void:
	sim_world = SimWorld.new(42)
	map_view.build(sim_world.terrain)
	road_mesh_builder.setup(sim_world)
	zone_overlay.setup(sim_world)
	building_view.setup(sim_world)
	var cam_cfg: Dictionary = sim_world.tuning.get("camera", {}) as Dictionary
	var world_w: float = float(sim_world.width) * sim_world.terrain.tile_size
	var world_h: float = float(sim_world.height) * sim_world.terrain.tile_size
	camera_rig.configure(world_w, world_h, cam_cfg)
	tool_controller.setup(sim_world, camera_rig)
	toolbar.setup(tool_controller)
