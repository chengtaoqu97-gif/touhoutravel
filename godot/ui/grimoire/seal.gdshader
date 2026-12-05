shader_type canvas_item;
uniform float remaining : hint_range(0.,1.) = 0.;
uniform float charged = 0.;
uniform bool down = false;
void fragment(){
 vec2 uv = down ? vec2(1.)-UV : UV;
 vec4 seal = texture(TEXTURE,uv);
 vec2 p=UV-.5;
 float angle=fract(atan(p.x,-p.y)/6.2831853+1.);
 float shadow=1.-.65*step(angle,remaining)*step(.001,remaining);
 float ring=1.-smoothstep(.012,.064,abs(length(p)-.425));
 seal.rgb=seal.rgb*shadow+vec3(.49,.32,.08)*ring*charged*(.58+.42*sin(TIME*3.));
 COLOR=seal;
}
