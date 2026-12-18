struct FrameParams { float2 resolution; float time; float samples; };   // matches SCFrameParams

vertex float4 scene_vertex(uint vid [[vertex_id]]) {
  return float4(vid == 1 ? 3.0 : -1.0, vid == 2 ? 3.0 : -1.0, 0.0, 1.0);
}

fragment float4 scene_fragment(float4 pos [[position]], constant FrameParams &u [[buffer(0)]]) {
  // Metal's pixel origin is the top left; the scene's is the bottom left, as in WebGL.
  return float4(render(float2(pos.x, u.resolution.y - pos.y), u.resolution, u.time, u.samples), 1.0);
}
