package shaders;

import flixel.system.FlxAssets.FlxShader;

/** Native shared 3D scene: ray-marched solids and intersected character planes. */
class ChromeWorld3DShader extends FlxShader
{
    @:glFragmentSource('
        #pragma header
        uniform float uTime;
        uniform float uAspect;
        uniform vec3 uEye;
        uniform vec3 uForward;
        uniform vec3 uRight;
        uniform vec3 uUp;
        uniform sampler2D uBoyfriend;
        uniform sampler2D uOpponent;
        uniform vec4 uBFRect;
        uniform vec4 uDadRect;
        uniform vec2 uVisible;
        uniform vec2 uFlip;
        uniform vec2 uOpacity;

        float noiseHash(vec2 p) { return fract(sin(dot(p, vec2(127.1,311.7))) * 43758.5453); }
        float noise2(vec2 p) {
            vec2 c = floor(p), f = fract(p);
            f = f*f*(3.0-2.0*f);
            return mix(mix(noiseHash(c),noiseHash(c+vec2(1,0)),f.x),
                mix(noiseHash(c+vec2(0,1)),noiseHash(c+vec2(1,1)),f.x),f.y);
        }
        vec3 sunlight() { return normalize(vec3(0.62,0.27,0.85)); }
        vec3 sky(vec3 rd) {
            vec2 p = rd.xz / max(rd.y+0.16,0.035)*1.8 + vec2(uTime*0.012,0);
            float clouds = 0.0, weight = 0.55;
            for(int i=0;i<5;i++) {
                clouds += noise2(p)*weight;
                p = mat2(1.6,-1.2,1.2,1.6)*p+5.7;
                weight *= 0.5;
            }
            vec3 col = mix(vec3(0.21,0.46,0.8),vec3(0.94,0.95,0.96),smoothstep(0.3,0.7,clouds));
            col = mix(col,vec3(0.76,0.86,0.93),exp(-max(rd.y,0.0)*7.0)*0.65);
            float sun = max(dot(rd,sunlight()),0.0);
            col += vec3(1.0,0.84,0.56)*(pow(sun,96.0)*0.6+pow(sun,1200.0)*2.0);
            return col;
        }
        float box(vec3 p,vec3 b) {
            vec3 q=abs(p)-b;
            return length(max(q,0.0))+min(max(q.x,max(q.y,q.z)),0.0);
        }
        vec2 nearShape(vec2 a,vec2 b) { return a.x<b.x?a:b; }
        vec2 scene(vec3 p) {
            vec2 d=vec2(length(p-vec3(0.0,3.4,5.6))-1.05,1.0);
            d=nearShape(d,vec2(length(p-vec3(-1.8,0.65,4.6))-0.65,1.0));
            d=nearShape(d,vec2(length(p-vec3(1.6,0.85,5.8))-0.85,1.0));
            d=nearShape(d,vec2(box(p-vec3(-3.5,1.5,8.0),vec3(0.85,1.5,0.85)),2.0));
            d=nearShape(d,vec2(box(p-vec3(-2.4,0.9,7.0),vec3(1.0,0.9,0.8)),3.0));
            vec3 c=p-vec3(-2.3,2.0,9.0);
            d=nearShape(d,vec2(max(length(c.xz)-0.65,abs(c.y)-2.0),4.0));
            d=nearShape(d,vec2(box(p-vec3(2.5,3.1,9.0),vec3(0.7,3.1,0.7)),2.0));
            vec3 q=p-vec3(5.3,0.0,8.5);
            d=nearShape(d,vec2(max((abs(q.x)+abs(q.z)+q.y*0.7-2.1)*0.57,-q.y),5.0));
            q=p-vec3(2.1,4.1+sin(uTime*0.55)*0.12,7.2);
            float a=uTime*0.17;
            q.xz=mat2(cos(a),-sin(a),sin(a),cos(a))*q.xz;
            return nearShape(d,vec2((abs(q.x)+abs(q.y)+abs(q.z)-1.25)*0.577,3.0));
        }
        vec3 normalAt(vec3 p) {
            vec2 e=vec2(0.003,0);
            return normalize(vec3(scene(p+e.xyy).x-scene(p-e.xyy).x,
                scene(p+e.yxy).x-scene(p-e.yxy).x,scene(p+e.yyx).x-scene(p-e.yyx).x));
        }
        vec3 floorColor(vec3 p) {
            vec2 grid=p.xz*0.45;
            // Smooth the pattern near the horizon to avoid checkerboard shimmer.
            float blur=clamp(length(p.xz-uEye.xz)*0.012,0.0,1.0);
            float check=mod(floor(grid.x)+floor(grid.y),2.0);
            check=mix(check,0.5,blur*blur);
            return mix(vec3(0.065,0.1,0.16),vec3(0.86,0.91,0.95),check);
        }
        vec3 shade(vec3 p,vec3 rd,float id) {
            vec3 n=normalAt(p), l=sunlight();
            float spec=pow(max(dot(reflect(-l,n),-rd),0.0),72.0);
            if(id<1.5) {
                vec3 r=reflect(rd,n);
                vec3 col=sky(r);
                if(r.y < -0.005) col=floorColor(p+r*(-p.y/r.y));
                return col*0.9+vec3(1.0,0.93,0.8)*spec*0.65;
            }
            vec3 base=vec3(0.44,0.33,0.76);
            if(id>2.5) base=vec3(0.75,0.54,0.2);
            if(id>3.5) base=vec3(0.12,0.63,0.61);
            if(id>4.5) base=vec3(0.23,0.78,0.43);
            return base*(0.36+0.64*max(dot(n,l),0.0))+spec*0.22;
        }
        // The characters are intersected in world space, not overlaid in screen space.
        vec4 actor(vec3 ro,vec3 rd,vec4 rect,float z,sampler2D tex,float flip,inout float limit) {
            vec3 right=normalize(vec3(uRight.x,0,uRight.z));
            vec3 normal=vec3(-right.z,0,right.x);
            vec3 center=vec3(rect.x,rect.y+rect.w*0.5,z);
            float denom=dot(rd,normal);
            if(abs(denom)<0.0001) return vec4(0);
            float t=dot(center-ro,normal)/denom;
            if(t<0.015 || t>limit) return vec4(0);
            vec3 delta=ro+rd*t-center;
            vec2 uv=vec2(dot(delta,right)/max(rect.z,0.001)+0.5,0.5-delta.y/max(rect.w,0.001));
            if(min(uv.x,uv.y)<0.0 || max(uv.x,uv.y)>1.0) return vec4(0);
            if(flip>0.5) uv.x=1.0-uv.x;
            vec4 color=texture2D(tex,uv);
            if(color.a<0.01) return vec4(0);
            limit=t;
            return color;
        }
        vec3 traceObjects(vec3 ro,vec3 rd,float limit,vec3 background) {
            float t=0.025;
            vec2 hit=vec2(1,0);
            for(int i=0;i<64;i++) {
                hit=scene(ro+rd*t);
                if(hit.x<0.006 || t>limit) break;
                t+=hit.x*0.85;
            }
            vec3 color=background;
            float depth=limit;
            if(t<limit && hit.x<0.02) {
                color=shade(ro+rd*t,rd,hit.y);
                depth=t;
            }
            // Both cards have the same depth. Their rectangles do not overlap normally.
            if(uVisible.x>0.5) {
                vec4 c=actor(ro,rd,uBFRect,-1.0,uBoyfriend,uFlip.x,depth);
                c*=uOpacity.x;
                color=color*(1.0-c.a)+c.rgb;
            }
            if(uVisible.y>0.5) {
                vec4 c=actor(ro,rd,uDadRect,-1.0,uOpponent,uFlip.y,depth);
                c*=uOpacity.y;
                color=color*(1.0-c.a)+c.rgb;
            }
            return color;
        }
        void main() {
            vec2 uv=openfl_TextureCoordv;
            vec2 screen=vec2((uv.x-0.5)*uAspect,0.5-uv.y);
            vec3 rd=normalize(uForward*1.05+uRight*screen.x+uUp*screen.y);
            float limit=50.0;
            vec3 color=sky(rd);
            if(rd.y < -0.001) {
                float t=-uEye.y/rd.y;
                if(t>0.0 && t<limit) {
                    limit=t;
                    vec3 p=uEye+rd*t;
                    vec3 reflected=traceObjects(p+vec3(0,0.02,0),reflect(rd,vec3(0,1,0)),50.0,sky(reflect(rd,vec3(0,1,0))));
                    float fresnel=0.28+0.35*pow(1.0-abs(rd.y),4.0);
                    color=mix(floorColor(p),reflected,fresnel);
                    color=mix(color,sky(rd),1.0-exp(-t*0.006));
                }
            }
            color=traceObjects(uEye,rd,limit,color);
            gl_FragColor=vec4(color,1.0)*openfl_Alphav;
        }
    ')
    public function new()
    {
        super();
    }
}
