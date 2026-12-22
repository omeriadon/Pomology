#include <metal_stdlib>
using namespace metal;

// Draws a finish as a capsule of the real material under studio light. FinishAppearance.swift supplies the values.

struct FinishValues {
	float3 base, lit, shaded;
	float metallic, roughness, gloss, grain, grainSize, brushing, weave, depth;
};

static FinishValues readSurface(device const float *v) {
	return {
		float3(v[0], v[1], v[2]), float3(v[3], v[4], v[5]), float3(v[6], v[7], v[8]),
		v[9], v[10], v[11], v[12], v[13], v[14], v[15], v[16]
	};
}

static float finishHash(float2 p) {
	float3 q = fract(float3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

static float finishNoise(float2 p) {
	float2 cell = floor(p), f = fract(p);
	f = f * f * (3 - 2 * f);
	return mix(
		mix(finishHash(cell), finishHash(cell + float2(1, 0)), f.x),
		mix(finishHash(cell + float2(0, 1)), finishHash(cell + 1), f.x), f.y
	);
}

// The studio a surface reflects: a soft box above, a dark horizon and light bounced off the table.
// `up` is how far the surface leans to the light. 0.5 is even light, so a flat face shows its recorded colour.
static float studioLight(float up, float roughness, float metallic) {
	float blur = mix(0.03, 0.55, roughness);
	float box = smoothstep(0.16 - blur * 0.3, 0.2 + blur, up) * (1 - 0.45 * smoothstep(0.72 - blur * 0.2, 0.78 + blur, up));
	float horizon = smoothstep(0.1 - blur * 0.2, 0.16 + blur, -up);
	float table = smoothstep(0.5 - blur * 0.2, 0.56 + blur, -up);
	float strength = mix(1.0, 0.7, roughness) * mix(0.5, 1.0, metallic);
	return 0.5 + strength * (0.46 * box - 0.4 * horizon + 0.5 * table * (1 - roughness * 0.7));
}

static float3 shadeSurface(FinishValues s, float2 position, float2 normal) {
	float lean = min(length(normal), 1.0);
	// The key light is up and a little to the left.
	float up = dot(normal, normalize(float2(-0.1, -1)));
	float light = studioLight(up, s.roughness, s.metallic);

	float size = mix(0.3, 1.3, s.grainSize);
	float speckle = 0.85 * finishHash(floor(position / size)) + 0.15 * finishNoise(position / (size * 2));
	light += (speckle - 0.5) * s.grain * 0.4;

	// Long strokes with finer scratches between them.
	float lines = 0.3 * finishNoise(position * float2(0.01, 1.7))
		+ 0.35 * finishNoise(position * float2(0.025, 2.6) + 40)
		+ 0.35 * finishNoise(position * float2(0.06, 3.1) + 90);
	float scratch = (smoothstep(0.25, 0.75, lines) - 0.5) * s.brushing;
	light += scratch * 0.32;

	// Knitted loops in offset rows.
	float2 loop = position / float2(2.6, 2.1);
	loop.x += 0.5 * fmod(floor(loop.y), 2.0);
	float yarn = 1 - smoothstep(0.12, 0.62, length((fract(loop) - 0.5) * float2(1, 1.1)));
	light += (yarn - 0.55) * s.weave * 0.75;

	// Cloth has no reflections, so its roundness is plain shading.
	light += s.weave * 0.3 * up;

	light = saturate(light);
	float3 colour = light < 0.5 ? mix(s.shaded, s.base, light * 2) : mix(s.base, s.lit, light * 2 - 1);

	// The scratches show even where the metal's own colours are close together.
	colour *= 1 + scratch * 0.16;

	// Colour below clear glass pools towards the edge, and glows where light leaves at the bottom.
	colour = mix(colour, s.shaded, s.depth * 0.45 * pow(lean, 3));
	colour = mix(colour, s.lit, s.depth * 0.55 * smoothstep(0.25, 0.85, -up));

	// The clear shine keeps the light's own white.
	float edge = mix(0.02, 0.4, s.roughness);
	float shine = smoothstep(0.24 - edge * 0.5, 0.26 + edge, up) * (1 - smoothstep(0.62, 0.7 + edge, up));
	float rim = pow(lean, 7);
	return mix(colour, float3(1), saturate(s.gloss * (0.34 * shine + 0.22 * rim)));
}

[[stitchable]] half4 finishSurface(float2 position, half4 current, float2 size, device const float *values, int count) {
	if (current.a <= 0 || count < 35) { return current; }

	// How far this point is from the capsule's middle line, and which way out it is.
	float radius = min(size.x, size.y) / 2;
	float2 p = position - size / 2;
	float2 reach = size / 2 - radius;
	float2 out = p - clamp(p, -reach, reach);
	float distance = length(out);
	float2 direction = distance > 0.001 ? out / distance : float2(0);

	// An edge is a raised band around the face. Most finishes have none.
	float inset = radius - distance;
	float band = values[0] > 0.5 ? clamp(radius * 0.24, 1.5, 7.0) : 0;
	float3 colour = shadeSurface(readSurface(values + 1), position, direction * pow(saturate(distance / (radius - band)), 2.1));
	if (band > 0) {
		float3 edge = shadeSurface(readSurface(values + 18), position, direction * mix(0.95, -0.7, saturate(inset / band)));
		colour = mix(edge, colour, smoothstep(band - 0.3, band + 0.3, inset));
		colour *= 1 - 0.4 * (1 - smoothstep(0.0, 0.8, abs(inset - band)));
	}
	// A hairline of shade keeps white finishes from melting into a white page.
	colour *= 1 - 0.16 * (1 - smoothstep(0.2, 0.9, inset));
	return half4(half3(colour), 1) * current.a;
}
