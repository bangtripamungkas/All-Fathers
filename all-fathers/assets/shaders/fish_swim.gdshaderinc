// Shared swimming deformation for every part of a fish (body, fins, eyes).
// The fish mesh is built with its head toward +Z and stores per-vertex data
// in COLOR:
//   COLOR.r = flex   (0 at a fin's base -> 1 at its edge)
//   COLOR.g = part   (0 body, 0.2 pectoral, 0.4 pelvic, 0.6 dorsal/anal, 0.8 tail fin, 1 eye)
//   COLOR.b = jaw    (1 = lower jaw, moves when the mouth opens)
//   COLOR.a = side   (0 left, 0.5 centre, 1 right)
// Per-fish values come from instance uniforms, set by FishModel.gd.

uniform float head_z = 0.15;          // z of the snout tip (model space)
uniform float tail_z = -0.15;         // z of the tail fin tip
uniform float wave_count = 0.9;       // body waves visible along the fish
uniform float wave_start = 0.35;      // 0..1 from the head: where bending starts
uniform float wave_amplitude = 0.07;  // lateral swing at the tail, as a fraction of length
uniform float head_yaw = 0.12;        // small counter-swing of the head
uniform float turn_curve = 0.22;      // how strongly the body curves in a turn
uniform float pectoral_swing = 0.25;  // pectoral fin flap, fraction of fin size
uniform float fin_ripple = 0.06;      // dorsal/anal fin ripple
uniform float jaw_drop = 0.012;       // how far the lower jaw drops when fully open
// Size-dependent proportions (0.6), scaled by the size_morph instance value
// (-1 = smallest of its kind .. +1 = largest): big fish get a relatively
// smaller head, a higher back, a thick tail base and bigger fins; small
// ones the opposite. Overall length is not changed (it is the fish's size).
uniform float morph_head = 0.07;
uniform float morph_back = 0.06;
uniform float morph_peduncle = 0.14;
uniform float morph_fins = 0.2;

instance uniform float swim_phase = 0.0;
instance uniform float swim_amp = 0.5;
instance uniform float turn_bend = 0.0;
instance uniform float fin_phase = 0.0;
instance uniform float jaw_open = 0.0;
instance uniform float size_morph = 0.0;

float fish_length() {
	return max(head_z - tail_z, 0.001);
}

// Lateral offset of the body midline at body position t (0 head -> 1 tail).
float fish_lateral(float t) {
	float len = fish_length();
	float env = smoothstep(wave_start - 0.25, 1.0, t);
	env = mix(head_yaw * (1.0 - t), 1.0, env);
	float wave = sin(swim_phase - t * wave_count * 6.2831853);
	float bend = turn_bend * turn_curve * t * t;
	return (wave * wave_amplitude * swim_amp * env + bend) * len;
}

// Body proportions for the fish's size (see size_morph).
void fish_size_shape(inout vec3 v, float t, float flex, float part) {
	float m = size_morph;
	float head_w = 1.0 - smoothstep(0.12, 0.32, t);
	float back_w = smoothstep(0.15, 0.35, t) * (1.0 - smoothstep(0.55, 0.75, t));
	float ped_w = smoothstep(0.58, 0.76, t) * (1.0 - smoothstep(0.88, 1.0, t));
	float s = 1.0 - morph_head * m * head_w + morph_peduncle * m * ped_w;
	v.x *= s;
	v.y *= s;
	if (v.y > 0.0) {
		v.y *= 1.0 + morph_back * m * back_w;
	}
	if (part > 0.1 && part < 0.9) {
		// Fins grow toward their edge (their base stays on the body).
		float g = 1.0 + morph_fins * m * flex;
		v.y *= g;
		if (part < 0.7) {
			v.x *= g;
		}
	}
}

void fish_deform(inout vec3 v, inout vec3 n, vec4 data) {
	float len = fish_length();
	float t = clamp((head_z - v.z) / len, 0.0, 1.0);
	float flex = data.r;
	float part = data.g;
	float side = data.a * 2.0 - 1.0;
	if (abs(size_morph) > 0.001) {
		fish_size_shape(v, t, flex, part);
	}

	// Fins move on top of the body wave.
	if (part > 0.1 && part < 0.3) {
		// Pectoral fins: rowing flap, stronger at the fin edge.
		v.x += side * flex * pectoral_swing * len * 0.12 * sin(fin_phase + flex * 1.5);
		v.y += flex * pectoral_swing * len * 0.04 * cos(fin_phase);
	} else if (part > 0.3 && part < 0.5) {
		v.x += side * flex * len * 0.015 * sin(fin_phase * 0.7 + 1.0);
	} else if (part > 0.5 && part < 0.7) {
		v.x += flex * fin_ripple * len * 0.25 * sin(swim_phase * 1.3 - t * 9.0);
	} else if (part > 0.7 && part < 0.9) {
		// The tail fin trails the body wave, its edge lagging behind.
		v.x += flex * len * 0.05 * swim_amp * sin(swim_phase - 1.2 - flex * 1.4);
	}
	if (data.b > 0.0) {
		v.y -= data.b * jaw_open * jaw_drop;
	}

	float x0 = fish_lateral(t);
	float slope = (fish_lateral(min(t + 0.02, 1.0)) - x0) / (0.02 * len);
	v.x += x0;
	// Tilt the normal to follow the bent body (dx/dz = -slope, since t grows toward -z).
	n = normalize(vec3(n.x - slope * n.z, n.y, n.z + slope * n.x));
}
