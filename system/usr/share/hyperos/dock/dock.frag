#version 440
layout(location=0) in vec2 qt_TexCoord0; layout(location=0) out vec4 fragColor;
layout(std140,binding=0) uniform buf{mat4 qt_Matrix;float qt_Opacity;vec2 size;vec2 origin;vec2 imgPos;vec2 imgSize;float radius;float dark;};
layout(binding=1) uniform sampler2D source;
float sd(vec2 p){vec2 q=abs(p)-size*.5+radius;return min(max(q.x,q.y),0.)+length(max(q,0.))-radius;}
vec3 tap(vec2 s){return texture(source,(s-imgPos)/imgSize).rgb;}
void main(){
 vec2 P=qt_TexCoord0*size,p=P-size*.5; float d=sd(p), aa=clamp(.5-d,0.,1.);
 vec2 n=normalize(vec2(sd(p+vec2(1,0))-sd(p-vec2(1,0)),sd(p+vec2(0,1))-sd(p-vec2(0,1)))+1e-5);
 float t=clamp(1.+d/(size.y*.42),0.,1.), bend=pow(t,2.5)*size.y*.55;
 vec2 Q=origin+size*.5+p*.92-n*bend; vec2 ab=n*t*t*6.;
 vec3 c=vec3(tap(Q-ab).r,tap(Q).g,tap(Q+ab).b);
 c=mix(c,vec3(1.-dark),.14);
 float rim=smoothstep(-2.5,-.5,d), lit=pow(abs(dot(n,normalize(vec2(-.6,-.8)))),2.);
 c+=rim*(.15+.55*lit)+pow(t,5.)*.1*lit;
 fragColor=vec4(c,1.)*aa*qt_Opacity;}
