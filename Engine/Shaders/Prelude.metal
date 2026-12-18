// Lets Scene.glsl compile as Metal. build.sh joins: this file, the LOOP_SECONDS line,
// Scene/Scene.glsl, then Kernel.metal, into build/gen/Scene.metal. The Mac compiles that
// at run time, so no Metal compiler is needed to build.
#include <metal_stdlib>
using namespace metal;
typedef float2 vec2;
typedef float3 vec3;
typedef float4 vec4;
#define ATAN2(y, x) atan2((y), (x))
#define mod(x, y) ((x) - (y) * floor((x) / (y)))     // GLSL's mod; Metal's fmod rounds differently
