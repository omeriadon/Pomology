#include <metal_stdlib>
using namespace metal;

// Looks out from the middle of a panorama. PanoramaView.swift supplies the direction and how much is in view.
// Angles are in radians, and pitch is positive looking up.
[[stitchable]] half4 panorama(float2 position, half4 current, float2 size, float yaw, float pitch, float fieldOfView, float up, float down, texture2d<half> picture) {
	constexpr sampler smooth(filter::linear, address::clamp_to_edge);

	float2 p = (position - size / 2) / (size.y / 2) * tan(fieldOfView / 2);
	float3 ray = normalize(float3(p.x, -p.y, 1));
	float s = sin(pitch), c = cos(pitch);
	ray = float3(ray.x, ray.y * c + ray.z * s, ray.z * c - ray.y * s);

	float longitude = atan2(ray.x, ray.z) + yaw;
	float latitude = asin(clamp(ray.y, -1.0, 1.0));
	// Wrapped by hand, because a repeating sampler doesn't repeat a picture that SwiftUI passes in.
	float2 place = float2(fract(longitude / (2 * M_PI_F) + 0.5), (up - latitude) / (up + down));
	return half4(picture.sample(smooth, place).rgb, 1) * current.a;
}
