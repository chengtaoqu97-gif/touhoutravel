shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, depth_test_disabled, fog_disabled, skip_vertex_transform;
// Hit feedback draws over terrain and water so rings are never cut by the horizon.
#include "res://shaders/combat/pool_sprite.gdshaderinc"
