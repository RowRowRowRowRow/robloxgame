// Effect building blocks. Everything is a function of time, so slow motion and replays are exact.
import * as THREE from 'three';
export const C = h => new THREE.Color(h);
export const clamp = (x, a = 0, b = 1) => Math.min(b, Math.max(a, x));
export const ss = (a, b, x) => { const t = clamp((x - a) / (b - a)); return t * t * (3 - 2 * t); };
export const lerp = (a, b, t) => a + (b - a) * t;
export const back = t => { t = clamp(t); return 1 + 2.7 * (t - 1) ** 3 + 1.7 * (t - 1) ** 2; };
export const bounce = t => { t = clamp(t); return Math.abs(Math.cos(t * t * 9.4)) * (1 - t) ** 2; };
let seed = 7; export const rnd = (a = 0, b = 1) => { seed = (seed * 16807) % 2147483647; return a + (b - a) * seed / 2147483647; };

export const NOISE = `
#define pw(a,b) pow(max(a,1e-5),b)
float h1(vec3 p){p=fract(p*.3183099+.1);p*=17.;return fract(p.x*p.y*p.z*(p.x+p.y+p.z));}
float vn(vec3 x){vec3 i=floor(x),f=fract(x);f=f*f*(3.-2.*f);
 return mix(mix(mix(h1(i),h1(i+vec3(1,0,0)),f.x),mix(h1(i+vec3(0,1,0)),h1(i+vec3(1,1,0)),f.x),f.y),
 mix(mix(h1(i+vec3(0,0,1)),h1(i+vec3(1,0,1)),f.x),mix(h1(i+vec3(0,1,1)),h1(i+vec3(1,1,1)),f.x),f.y),f.z);}
float fbm(vec3 p){return vn(p)*.55+vn(p*2.1+7.)*.28+vn(p*4.3+3.)*.17;}
float hexd(vec2 p){p=abs(p);return max(dot(p,vec2(.5,.8660254)),p.x);}
vec4 hexg(vec2 u){vec2 r=vec2(1.,1.7320508),h=r*.5;vec2 a=mod(u,r)-h,b=mod(u-h,r)-h;vec2 g=dot(a,a)<dot(b,b)?a:b;return vec4(g,u-g);}
vec3 spec(float t){t=fract(t)*5.;vec3 a=vec3(.03,.75,1.),b=vec3(.1,.27,1.),c=vec3(.33,.14,1.),d=vec3(1.,.13,.55),e=vec3(1.,.4,.25);
 return t<1.?mix(a,b,t):t<2.?mix(b,c,t-1.):t<3.?mix(c,d,t-2.):t<4.?mix(d,e,t-3.):mix(e,a,t-4.);}`;

const premul = { transparent: true, depthWrite: false, side: THREE.DoubleSide, blending: THREE.CustomBlending, blendSrc: THREE.OneFactor, blendDst: THREE.OneMinusSrcAlphaFactor };

/* ---------- particles ---------- */
export const SH = { dot: 0, spark: 1, star: 2, flake: 3, ring: 4, puff: 5, shard: 6, paper: 7, feather: 8 };
export class Burst {
  constructor(o) {
    o = { n: 40, at: [0, 0, 0], r: .2, dir: 'sphere', up: 0, speed: [3, 9], g: -9, drag: 2, life: [.4, .9], size: [.1, .3], cols: ['#fff'], shape: 'dot', add: 1, t: 0, over: .03, glow: 1.5, stretch: 0, spin: 4, ...o };
    const n = o.n, g = new THREE.InstancedBufferGeometry(), q = new THREE.PlaneGeometry(1, 1); g.index = q.index; g.attributes.position = q.attributes.position; g.attributes.uv = q.attributes.uv; g.instanceCount = n;
    const P = [], V = [], K = [], D = [], v = new THREE.Vector3();
    for (let i = 0; i < n; i++) {
      const a = rnd(0, 6.283), z = rnd(-1, 1), s = Math.sqrt(1 - z * z);
      if (o.dir === 'ring') v.set(Math.cos(a), rnd(0, .25), Math.sin(a)); else if (o.dir === 'up') v.set(rnd(-.35, .35), 1, rnd(-.35, .35)); else if (o.dir === 'dome') v.set(s * Math.cos(a), Math.abs(z), s * Math.sin(a)); else v.set(s * Math.cos(a), z, s * Math.sin(a));
      P.push(o.at[0] + v.x * o.r * rnd(.5, 1), o.at[1] + (o.dir === 'ring' ? .1 : v.y * o.r), o.at[2] + v.z * o.r * rnd(.5, 1));
      const sp = rnd(...o.speed); V.push(v.x * sp, v.y * sp + o.up, v.z * sp);
      const c = C(o.cols[i % o.cols.length]); K.push(c.r * o.glow, c.g * o.glow, c.b * o.glow);
      D.push(o.t + rnd(0, o.over), rnd(...o.life), rnd(...o.size), rnd());
    }
    const at = (k, a, s) => g.setAttribute(k, new THREE.InstancedBufferAttribute(new Float32Array(a), s)); at('aP', P, 3); at('aV', V, 3); at('aK', K, 3); at('aD', D, 4);
    this.m = new THREE.Mesh(g, new THREE.ShaderMaterial({ ...premul, uniforms: { t: { value: 0 }, w: { value: new THREE.Vector4(o.g, o.drag, o.stretch, o.spin) }, s: { value: SH[o.shape] }, ad: { value: o.add } },
      vertexShader: `attribute vec3 aP,aV,aK;attribute vec4 aD;uniform float t;uniform vec4 w;varying vec2 q;varying vec3 k;varying float a,r;
      void main(){float x=t-aD.x,l=clamp(x/aD.y,0.,1.);q=uv*2.-1.;k=aK;r=aD.w;a=x<0.||x>aD.y?0.:1.;a*=smoothstep(1.,.55,l);
       float e=exp(-w.y*x);vec3 p=aP+aV*(1.-e)/w.y+vec3(0,.5*w.x*x*x,0);p.y=max(p.y,.06);vec3 v=aV*e+vec3(0,w.x*x,0);
       vec4 m=modelViewMatrix*vec4(p,1.);vec3 vv=(modelViewMatrix*vec4(v,0.)).xyz;float sz=aD.z*(1.-.45*l)*smoothstep(0.,.06,l+.02);vec2 o=position.xy*sz;
       if(w.z>0.){vec2 d=normalize(vv.xy+1e-4);o.x*=1.+length(vv.xy)*w.z;o=d*o.x+vec2(-d.y,d.x)*o.y;}else{float g=aD.w*6.28+x*w.w*(aD.w>.5?1.:-1.);o=mat2(cos(g),sin(g),-sin(g),cos(g))*o;}
       m.xy+=o*step(.001,a);gl_Position=projectionMatrix*m;}`,
      fragmentShader: `varying vec2 q;varying vec3 k;varying float a,r;uniform float s,ad;uniform float t;${NOISE}
      void main(){float d=length(q),m=0.;vec3 c=k;
       if(s<.5)m=pw(max(0.,1.-d),1.6);else if(s<1.5){m=smoothstep(1.,.2,abs(q.y))*smoothstep(1.,.3,abs(q.x));c+=smoothstep(.5,0.,abs(q.y))*.8;}
       else if(s<2.5){vec2 u=abs(q);m=smoothstep(.0,.16,.34-pw(u.x*u.y,.5)*1.7-d*.26);c+=smoothstep(.4,0.,d)*.8;}
       else if(s<3.5){float g=atan(q.y,q.x);g=abs(mod(g+.5236,1.0472)-.5236);vec2 u=d*vec2(cos(g),sin(g));float b=min(u.y,min(abs(u.x-.55-u.y*.6),abs(u.x-.8-u.y*.6))+step(.3,u.y));m=smoothstep(.09,.03,b)*step(d,.98);}
       else if(s<4.5)m=smoothstep(.18,0.,abs(d-.78));
       else if(s<5.5){float n=fbm(vec3(q*1.6+r*30.,r*9.));m=smoothstep(.95,.35,d+n*.55-.2);c*=.75+.35*smoothstep(-.8,.8,q.y+n);}
       else if(s<6.5){m=step(abs(q.x)*1.3+q.y*.6,.55)*step(-.9,q.y);c*=.7+.6*step(0.,q.x);}
       else if(s<7.5){m=step(abs(q.x),.95)*step(abs(q.y),.5);c*=.65+.45*sin(t*14.+r*40.);}
       else {float x=q.x*1.02,y=q.y*2.6;m=smoothstep(1.,.9,x*x+y*y*(1.4-x));c*=.8+.3*step(.08,abs(y));}
       m*=a;gl_FragColor=vec4(c*m,m*(1.-ad));}` }));
    this.m.frustumCulled = false; this.m.renderOrder = o.add ? 6 : 5;
  }
  update(t) { this.m.material.uniforms.t.value = t; }
}

/* ---------- shader quads: ground marks, flashes, beams ---------- */
const VS = 'varying vec2 q;varying vec3 wp;void main(){q=uv*2.-1.;wp=(modelMatrix*vec4(position,1.)).xyz;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}';
function shaderMesh(geo, frag, u = {}) { const m = new THREE.Mesh(geo, new THREE.ShaderMaterial({ ...premul, uniforms: { t: { value: 0 }, a: { value: C('#fff') }, b: { value: C('#fff') }, ...u }, vertexShader: VS, fragmentShader: `uniform float t;uniform vec3 a,b;varying vec2 q;varying vec3 wp;${NOISE}\n${frag}` })); m.renderOrder = 4; m.frustumCulled = false; return m; }

/* styles: 0 orbit, 1 lava cracks, 2 spectrum facets, 3 sun swirl, 4 hexes, 5 ice, 6 gold rays */
export class Ground {
  constructor(style, a, b, at, t0, size = 7, life = 1.6) {
    this.t0 = t0; this.life = life; this.m = shaderMesh(new THREE.PlaneGeometry(size * 2, size * 2), `uniform float s,L;
    void main(){float d=length(q),g=atan(q.y,q.x),x=t/L,R=1.-exp(-t*7.),f=smoothstep(1.,.45,x);vec3 c=vec3(0.);float al=0.;
     float w=smoothstep(.09*(1.2-x),0.,abs(d-R*.96))*(1.-x)*step(d,1.);float in_=smoothstep(R,R-.12,d);
     if(s<.5){for(int i=0;i<4;i++){float r=(.24+.2*float(i))*R;float p=smoothstep(.014,0.,abs(d-r));float an=g*(i==1||i==3?-1.:1.)+t*(3.-float(i)*.5);c+=mix(a,b,float(i)/3.)*p*(.4+1.8*pw(.5+.5*sin(an),8.));}c+=a*.5*in_*pw(1.-d,2.)*2.;c+=b*smoothstep(.985,1.,h1(vec3(floor(q*46.),1.)))*in_*3.;}
     else if(s<1.5){float n=abs(fbm(vec3(q*5.,2.))-.45)+abs(fbm(vec3(q*11.,5.))-.45)*.25;float k=smoothstep(.07*(1.-x*.6),.0,n)*smoothstep(R,R-.3,d+fbm(vec3(q*4.,1.))*.25);c+=mix(a,b,k)*k*3.;al=.65*smoothstep(R*.9,.1,d+fbm(vec3(q*6.,9.))*.4);}
     else if(s<2.5){float k=floor((g+3.1416)/6.2832*18.);float r=h1(vec3(k,3.,1.));float e=step(d,R*(.45+.5*r));float ed=fract((g+3.1416)/6.2832*18.);c+=spec(k/18.+d*.25)*e*(.35+.9*step(.5,ed))*(1.-d)*1.7;c+=vec3(1.)*e*smoothstep(.05,0.,min(ed,1.-ed)*d*2.)*.8;}
     else if(s<3.5){float k=.5+.5*sin(g*3.-d*14.+t*9.);c+=mix(b,a,d)*pw(k,3.)*in_*(1.-d)*1.8;float ry=pw(.5+.5*cos(g*14.),6.);c+=b*ry*in_*smoothstep(1.,.2,d)*1.1;}
     else if(s<4.5){vec4 h=hexg(q*9.);float r=length(h.zw)/9.;float e=hexd(h.xy);float p=smoothstep(.16,0.,abs(r-R*.95+.05))+.5*in_*step(.62,h1(vec3(h.zw,1.)))*(1.-x);c+=mix(a,b,h1(vec3(h.zw,7.)))*p*(smoothstep(.36,.47,e)*2.2+.45)*step(r,.97);}
     else if(s<5.5){float r=R*(.82+.16*vn(vec3(cos(g)*4.,sin(g)*4.,1.)));float k=smoothstep(r,r-.015,d);float n=abs(fbm(vec3(q*4.,8.))-.47);float cr=smoothstep(.018,0.,n);float rim=smoothstep(.07,0.,abs(d-r));c+=k*(mix(a,b,.35+.4*fbm(vec3(q*9.,1.)))*.75+cr*1.1+pw(max(0.,sin(q.x*7.+q.y*5.)),14.)*.35)+rim*k*1.2;al=k*.85;}
     else {float ry=pw(.5+.5*cos(g*20.),5.);c+=mix(a,b,ry)*ry*in_*smoothstep(1.,.15,d)*2.;float r=smoothstep(.02,0.,abs(d-R*.55))+smoothstep(.012,0.,abs(d-R*.6));c+=a*r*1.6;}
     c+=mix(a,vec3(1.),.4)*w*2.;gl_FragColor=vec4(c*f,al*f)*step(0.,t)*step(d,1.);}`, { s: { value: style }, L: { value: life } });
    this.m.rotation.x = -Math.PI / 2; this.m.position.set(at[0], .035, at[2]); this.m.material.uniforms.a.value = C(a); this.m.material.uniforms.b.value = C(b); this.m.renderOrder = 2;
  }
  update(t) { const x = t - this.t0; this.m.visible = x >= 0 && x < this.life; this.m.material.uniforms.t.value = x; }
}
/* styles: 0 corona, 1 sunburst, 2 prism rays, 3 lens ring */
export class Flash {
  constructor(style, a, b, at, t0, size = 6, life = .5) {
    this.t0 = t0; this.life = life; this.bill = true; this.m = shaderMesh(new THREE.PlaneGeometry(size * 2, size * 2), `uniform float s,L;
    void main(){float d=length(q),g=atan(q.y,q.x),x=clamp(t/L,0.,1.),f=(1.-x)*(1.-x),e=smoothstep(1.,.5,d);float n=vn(vec3(cos(g)*5.,sin(g)*5.,t*3.));float R=1.-exp(-x*4.);
     vec3 c=vec3(0.);float core=exp(-d*d*(14.+60.*x));
     if(s<.5){float r=pw(max(0.,1.-d),3.)*(.5+1.6*n);c=mix(b,a,min(1.,d*2.2))*r*1.5+a*smoothstep(.05,0.,abs(d-R*.9))*1.2;}
     else if(s<1.5){float r=pw(.5+.5*cos(g*12.+n*2.),4.)*pw(max(0.,1.-d),1.5);c=mix(b,a,min(1.,d*2.))*r*1.9+b*core*1.2;}
     else if(s<2.5){float r=pw(vn(vec3(cos(g)*9.,sin(g)*9.,2.)),2.)*pw(max(0.,1.-d),1.3);c=spec(g/6.2832+d*.4)*r*3.6;}
     else {c=a*smoothstep(.1,0.,abs(d-R*.85))*1.5+b*exp(-abs(q.y)*42.)*exp(-abs(q.x)*2.)*2.;}
     c+=vec3(1.)*core*.8*f;c*=.8;gl_FragColor=vec4(c*f*e,min(.55,dot(c,vec3(.25)))*f*e);}`, { s: { value: style }, L: { value: life } });
    this.m.material.uniforms.a.value = C(a); this.m.material.uniforms.b.value = C(b); this.m.position.set(...at); this.m.renderOrder = 8; this.m.material.depthTest = false;
  }
  update(t) { const x = t - this.t0; this.m.visible = x >= 0 && x < this.life; this.m.material.uniforms.t.value = x; }
}
export function beam(a, b, r = 1.6, h = 16) {   // energy column, drive with .material.uniforms.k (0..1)
  const m = shaderMesh(new THREE.CylinderGeometry(r, r * .8, h, 40, 1, true), `uniform float k;void main(){float y=q.y*.5+.5;float n=fbm(vec3(q.x*6.,y*5.-t*7.,1.));float s=pw(abs(sin(q.x*9.42+n*3.)),6.);float m=(n*.7+s*.8)*smoothstep(1.,.3,y)*k;vec3 c=mix(a,b,n*n*1.2)*m;gl_FragColor=vec4(c,min(.8,m*.6));}`, { k: { value: 0 } });
  m.material.uniforms.a.value = C(a); m.material.uniforms.b.value = C(b); m.position.y = h / 2; return m;
}

/* ---------- swing ribbons, one look per hammer ---------- */
export class Trail {
  constructor(style, a, b, N = 40) {
    this.N = N; const g = new THREE.BufferGeometry(), ix = [], uv = []; for (let i = 0; i <= N; i++) { uv.push(i / N, 0, i / N, 1); if (i < N) { const k = i * 2; ix.push(k, k + 1, k + 2, k + 1, k + 3, k + 2); } }
    this.p = new Float32Array((N + 1) * 6); g.setAttribute('position', new THREE.BufferAttribute(this.p, 3)); g.setAttribute('uv', new THREE.Float32BufferAttribute(uv, 2)); g.setIndex(ix);
    this.m = new THREE.Mesh(g, new THREE.ShaderMaterial({ ...premul, uniforms: { t: { value: 0 }, k: { value: 1 }, a: { value: C(a) }, b: { value: C(b) }, s: { value: style } }, vertexShader: 'varying vec2 q;void main(){q=uv;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}',
      fragmentShader: `uniform float t,k,s;uniform vec3 a,b;varying vec2 q;${NOISE}
      void main(){float u=clamp(q.x,0.,1.),v=clamp(q.y,0.,1.),f=pw(1.-u,1.4),ed=smoothstep(0.,.08,v)*smoothstep(1.,.92,v),al=0.;vec3 c;
       if(s<.5){float e=pw(1.-abs(v*2.-1.),1.5);c=mix(a,b,u)*e*2.2+vec3(1.)*smoothstep(.1,0.,abs(v-.5))*1.6*f;c+=b*step(.982,h1(vec3(floor(vec2(u*50.,v*12.)),2.)))*4.;}
       else if(s<1.5){float n=fbm(vec3(u*7.+t*4.,v*3.5,t*2.));float h=smoothstep(.1+u*.6,.5+u*.5,n+.35*(1.-u));c=mix(a,b,h*h*(1.-u))*h*1.7+vec3(1.,.8,.4)*smoothstep(.75,1.,h*(1.-u))*1.6;al=.5*(1.-h)*step(.25,n)*f;}
       else if(s<2.5){float st=floor(v*7.)/7.;float fc=.65+.5*step(.5,fract(u*9.+st*3.5));c=spec(st*.8+.02)*fc*1.7+vec3(1.)*smoothstep(.06,0.,abs(fract(v*7.)-.5)-.42)*.25;}
       else if(s<3.5){float n=fbm(vec3(u*5.+t*3.,v*2.5,1.));float cl=smoothstep(.35,.62,n+(1.-u)*.22);c=mix(b,vec3(1.),n)*cl*1.05;al=cl*.55;float z=abs(v-.5-.24*(abs(fract(u*4.)*2.-1.)*2.-1.));c+=a*(smoothstep(.09,.0,z)*2.8);}
       else if(s<4.5){vec4 h=hexg(vec2(u*13.,v*5.));float r=h1(vec3(h.zw,1.));float e=hexd(h.xy);c=mix(a*.8,b,r*r*.8)*step(u*1.1,r+.25)*(smoothstep(.36,.47,e)*1.3+.7)+b*smoothstep(.12,0.,abs(v-.5))*f*2.5;}
       else if(s<5.5){float n=vn(vec3(u*2.,v*34.,1.));c=mix(a,vec3(1.),n*n)*(.35+n*1.2);c+=vec3(1.)*smoothstep(.05,0.,abs(v-.95-.03*sin(u*40.)))*1.4;al=.35*n;}
       else{float fe=abs(fract(v*5.)-.5);float cut=smoothstep(1.05,.75,u+.32*abs(v-.5)+fe*.35);c=mix(a*.9,b,smoothstep(.55,1.,v)*.7+.6*smoothstep(.1,0.,fe))*cut*1.5;}
       float m=f*ed*k,q1=max(max(c.r,c.g),c.b);c=c*.8;al=max(al,.75*smoothstep(.15,.9,q1));gl_FragColor=vec4(c*m,al*m);}` })); this.m.frustumCulled = false; this.m.renderOrder = 3;
  }
  // at(t) gives a matrix; p0/p1 are the ribbon's edges in that space
  update(t, at, p0, p1, span, k) {
    this.m.visible = k > .004; if (!this.m.visible) return; const v = new THREE.Vector3(), u = this.m.material.uniforms; u.t.value = t; u.k.value = k;
    for (let i = 0; i <= this.N; i++) { const M = at(t - i / this.N * span); v.copy(p0).applyMatrix4(M).toArray(this.p, i * 6); v.copy(p1).applyMatrix4(M).toArray(this.p, i * 6 + 3); }
    this.m.geometry.attributes.position.needsUpdate = true;
  }
}

/* ---------- solid pieces that fly: place(i, t, dummy) ---------- */
export class Debris {
  constructor(geo, mat, n, place, cols) { this.m = new THREE.InstancedMesh(geo, mat, n); this.n = n; this.place = place; this.d = new THREE.Object3D(); this.m.frustumCulled = false; this.m.castShadow = true; if (cols) for (let i = 0; i < n; i++)this.m.setColorAt(i, C(cols[i % cols.length])); }
  update(t) { for (let i = 0; i < this.n; i++) { const d = this.d; d.position.set(0, 0, 0); d.rotation.set(0, 0, 0); d.scale.setScalar(1); this.place(i, t, d); d.updateMatrix(); this.m.setMatrixAt(i, d.matrix); } this.m.instanceMatrix.needsUpdate = true; }
}
// Thrown solids that bounce once, tumble and shrink away
export function scatter(geo, mat, n, at, t0, o = {}) {
  o = { speed: [4, 10], up: [4, 10], size: [.5, 1], life: 1.6, r: .4, g: 24, ...o }; const S = []; for (let i = 0; i < n; i++) { const a = i / n * 6.283 + rnd(-.3, .3), s = rnd(...o.speed); S.push([Math.cos(a) * s, rnd(...o.up), Math.sin(a) * s, rnd(...o.size), rnd(-9, 9), rnd(-9, 9), Math.cos(a) * o.r, Math.sin(a) * o.r]); }
  return new Debris(geo, mat, n, (i, t, d) => { const x = t - t0, p = S[i]; if (x < 0 || x > o.life) { d.scale.setScalar(0); return; } let y = at[1] + p[1] * x - o.g / 2 * x * x; const tl = (p[1] + Math.sqrt(p[1] * p[1] + 2 * o.g * Math.max(at[1] - .15, 0))) / o.g; if (x > tl) { const z = x - tl, v = p[1] * .35; y = .15 + Math.max(0, v * z - o.g / 2 * z * z); } d.position.set(at[0] + p[6] + p[0] * x, y, at[2] + p[7] + p[2] * x); const q = Math.min(x, tl + .3); d.rotation.set(p[4] * q, p[5] * q, p[4] * q * .5); d.scale.setScalar(p[3] * ss(o.life, o.life * .65, x)); }, o.cols);
}
