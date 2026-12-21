shader_type sky;

uniform vec4 sky_color : source_color = vec4(0.01, 0.01, 0.03, 1.0);
uniform vec4 star_color : source_color = vec4(0.85, 0.92, 1.0, 1.0);
uniform float star_density : hint_range(10.0, 200.0) = 80.0;
uniform float star_size : hint_range(0.001, 0.05) = 0.015;
uniform float twinkle_speed : hint_range(0.1, 5.0) = 1.5;
uniform float twinkle_intensity : hint_range(0.0, 1.0) = 0.4;

// Pseudo-random hash function to distribute stars and assign random phases
float random(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void sky() {
	// Base background color of the night sky
	vec3 color = sky_color.rgb;

	// Normalize the eye direction to map across the 3D sky dome
	vec3 dir = normalize(EYEDIR);
	
	// Convert 3D direction to spherical coordinates (latitude/longitude)
	float theta = atan(dir.x, dir.z);
	float phi = asin(clamp(dir.y, -1.0, 1.0));
	vec2 uv = vec2(theta, phi);

	// Create a grid based on star density
	vec2 grid_uv = uv * star_density;
	vec2 cell_id = floor(grid_uv);
	vec2 cell_uv = fract(grid_uv) - 0.5;

	// Check if this cell should contain a star using a random threshold
	float rnd = random(cell_id);
	if (rnd > 0.8) {
		// Randomize the star's position within its grid cell
		vec2 star_offset = (vec2(random(cell_id + 1.0), random(cell_id + 2.0)) - 0.5) * 0.6;
		float dist = length(cell_uv - star_offset);
		
		// Draw the star point using smoothstep for soft edges
		float star = smoothstep(star_size, 0.0, dist);
		
		// Calculate independent twinkling per star using TIME and its unique random ID
		float time_offset = rnd * 50.0;
		float twinkle = sin(TIME * twinkle_speed + time_offset) * 0.5 + 0.5;
		
		// Scale brightness slightly (twinkle) without letting it go to total black
		float final_twinkle = mix(1.0 - twinkle_intensity, 1.0 + twinkle_intensity, twinkle);
		
		// Add the star to the final pixel color
		color += star_color.rgb * star * final_twinkle;
	}

	COLOR = color;
}
