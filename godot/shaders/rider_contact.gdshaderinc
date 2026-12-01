// The same soft footprint falls on the terrain, shrine flooring and lake.
global uniform vec3 genso_rider_position;
global uniform vec3 genso_flight_velocity;
global uniform float genso_flight_active;

float rider_contact(vec3 surface) {
	vec3 gap=genso_rider_position-surface;
	if (gap.y < -.18 || gap.y>4.8 || dot(gap.xz,gap.xz)>16.) { return 0.; }
	vec2 direction=genso_flight_velocity.xz;
	float speed2=dot(direction,direction);
	direction=speed2>.04 ? direction*inversesqrt(max(speed2,.04)) : vec2(0.,1.);
	float broad=max(0.,gap.y)*.21;
	vec2 q=vec2(dot(gap.xz,vec2(direction.y,-direction.x)),dot(gap.xz,direction));
	q/=vec2(.42+broad,.49+.57*genso_flight_active+broad);
	float opacity=(1.-smoothstep(.12,4.8,gap.y))*.30;
	return opacity*exp(-1.68*dot(q,q));
}
