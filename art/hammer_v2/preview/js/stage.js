// Scene, materials, backdrop and the two blocky players.
import * as THREE from 'three';
import { RoundedBoxGeometry } from 'three/addons/geometries/RoundedBoxGeometry.js';
import { C, NOISE } from './fx.js';
export const U = { t: { value: 0 }, team: { value: C('#1fa8ff') }, heat: { value: 0 } };
export const TEAMS = { blue: ['#18a4ff', '#1c6fe8'], orange: ['#ff7a1a', '#f2560f'] };

/* Lit material with a coloured rim and a little self-light, so shapes stay readable against the backdrop */
export function pop(m, rim = '#8fb8ff', k = .5, self = 0) {
  m.userData.rim = { value: C(rim).multiplyScalar(k) }; m.userData.self = { value: self };
  m.onBeforeCompile = s => { s.uniforms.uRim = m.userData.rim; s.uniforms.uSelf = m.userData.self; s.fragmentShader = 'uniform vec3 uRim;uniform float uSelf;\n' + s.fragmentShader.replace('#include <emissivemap_fragment>', `#include <emissivemap_fragment>
  totalEmissiveRadiance+=uRim*pow(1.-saturate(dot(normalize(vViewPosition),normal)),3.);
  #ifdef USE_COLOR
  totalEmissiveRadiance+=vColor.rgb*uSelf;
  #endif`); }; return m;
}
const hot = (frag, u = {}) => new THREE.ShaderMaterial({ uniforms: { t: U.t, heat: U.heat, ...u }, vertexShader: 'varying vec3 p,n,v;void main(){p=position;n=normalize(normalMatrix*normal);vec4 m=modelViewMatrix*vec4(position,1.);v=normalize(-m.xyz);gl_Position=projectionMatrix*m;}', fragmentShader: `uniform float t,heat;varying vec3 p,n,v;${NOISE}\nvoid main(){float f=1.-max(0.,dot(normalize(n),v));${frag}}` });
export const lava = () => hot('float k=fbm(p*4.5+vec3(0,-t*.5,t*.2));k=smoothstep(.25,.75,k+heat*.25);vec3 c=mix(vec3(.55,.03,.0),vec3(1.05,.17,.01),smoothstep(0.,.5,k));c=mix(c,vec3(1.5,.68,.08),smoothstep(.55,1.,k));gl_FragColor=vec4(c*(1.+heat*.5),1.);');
export const plasma = () => hot('float k=fbm(p*5.+t*vec3(.7,-.9,.5));float w=abs(k-.5);vec3 c=mix(vec3(1.45,.82,.12),vec3(1.05,.26,.01),smoothstep(0.,.22,w));c+=vec3(.8,.35,.03)*pw(f,2.);gl_FragColor=vec4(c*(.9+heat*.6),1.);');
const planet = () => hot('float b=fbm(vec3(p.x*2.,p.y*9.+fbm(p*4.)*1.6,p.z*2.));vec3 c=mix(vec3(.9,.22,.12),vec3(1.2,.62,.2),smoothstep(.25,.5,b));c=mix(c,vec3(1.3,1.,.65),smoothstep(.52,.75,b));c*=.35+.75*max(0.,dot(normalize(n),normalize(vec3(.5,.7,.6))));c+=vec3(1.,.4,.8)*pw(f,3.)*(1.+heat*2.);gl_FragColor=vec4(c+vec3(.8,.3,.1)*heat*.5,1.);');
export function material(name, rim) {
  const P = o => new THREE.MeshPhysicalMaterial({ vertexColors: true, ...o }), S = o => new THREE.MeshStandardMaterial({ vertexColors: true, ...o });
  switch (name) {
    case 'metal': return pop(S({ metalness: 1, roughness: .24, envMapIntensity: 2.5 }), rim, .35, .1);
    case 'paint': return pop(P({ metalness: .1, roughness: .38, clearcoat: 1, clearcoatRoughness: .14 }), rim, .55, .08);
    case 'soft': return pop(S({ roughness: .62 }), rim, .4, .06);
    case 'paper': return pop(S({ roughness: .55, side: THREE.DoubleSide }), rim, .3, .3);
    case 'crystal': return pop(P({ metalness: .25, roughness: .06, clearcoat: 1, iridescence: 1, iridescenceIOR: 1.7, envMapIntensity: 2.6 }), rim, .7, .22);
    case 'ice': return pop(P({ metalness: 0, roughness: .07, clearcoat: 1, envMapIntensity: 2.2 }), '#9ff0ff', .9, .22);
    case 'glow': { const m = new THREE.MeshBasicMaterial({ vertexColors: true }); m.color.setScalar(1.25); return m; }
    case 'team': { const m = new THREE.MeshBasicMaterial(); m.userData.team = 1.15; return m; }
    case 'teamcloth': { const m = pop(S({ roughness: .8 }), rim, .4, .05); m.userData.team = 1; return m; }
    case 'lava': return lava(); case 'plasma': return plasma(); case 'planet': return planet();
    case 'rubber': return pop(S({ roughness: .75 }), rim, .3); default: return pop(S({ roughness: .7 }), rim, .3, .05);
  }
}

/* Backdrop styles: 0 stars, 1 embers, 2 facets, 3 clouds, 4 hexes, 5 rink lights, 6 rays */
export function backdrop() {
  const u = { t: U.t, a: { value: C('#000') }, b: { value: C('#000') }, c: { value: C('#000') }, s: { value: 0 }, dim: { value: 0 } };
  const sky = new THREE.Mesh(new THREE.SphereGeometry(70, 48, 32), new THREE.ShaderMaterial({ side: THREE.BackSide, depthWrite: false, uniforms: u, vertexShader: 'varying vec3 p;void main(){p=normalize(position);gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}',
    fragmentShader: `uniform float t,s,dim;uniform vec3 a,b,c;varying vec3 p;${NOISE}
    void main(){float y=p.y;float g=atan(p.z,p.x);vec3 k=mix(b,a,smoothstep(-.05,.65,y));k=mix(k,c,exp(-abs(y+.02)*7.)*.85);
     if(s<.5){vec3 q=floor(p*70.);float r=h1(q);k+=vec3(1.,.9,1.)*smoothstep(.45,.1,length(fract(p*70.)-.5))*step(.985,r)*(.5+.5*sin(t*2.+r*900.))*1.3;k+=c*.55*pw(fbm(p*3.),3.)*2.;}
     else if(s<1.5){k+=c*.7*pw(fbm(vec3(p.x*3.,p.y*2.-t*.12,p.z*3.)),2.5)*2.*smoothstep(.7,-.1,y);}
     else if(s<2.5){vec2 q=vec2(g*2.2,y*4.);q+=vec2(q.y*.5,0.);vec2 f=fract(q);float h=h1(vec3(floor(q),step(f.x+f.y,1.)));k*=.82+.4*h;k+=spec(h*.6+.05)*.1;}
     else if(s<3.5){float n=fbm(vec3(p.x*3.+t*.03,y*7.,p.z*3.));float cl=smoothstep(.48,.62,n)*smoothstep(.75,.15,y);k=mix(k,mix(vec3(.75,.88,1.),vec3(1.),smoothstep(.48,.75,n)),cl*.75);}
     else if(s<4.5){vec4 h=hexg(vec2(g*7.,y*11.));float r=h1(vec3(h.zw,3.));float e=hexd(h.xy);k*=.86+.25*r;k+=c*step(.9,r)*(.18+.14*sin(t*1.5+r*50.));k*=1.-.3*smoothstep(.45,.5,e);}
     else if(s<5.5){float q=pw(max(0.,sin(g*5.+sin(t*.3)*.4)),10.)*smoothstep(.9,.0,y);k+=vec3(.6,.9,1.)*q*.35;vec2 d=vec2(g*26.,y*22.);float r=h1(vec3(floor(d),1.));k+=mix(vec3(1.,.5,.4),vec3(.5,.8,1.),r)*step(y,.24)*step(.02,y)*smoothstep(.4,.1,length(fract(d)-.5))*step(.45,r)*.3;}
     else {float q=pw(.5+.5*cos(g*16.+t*.12),3.);k=mix(k,c,q*.34*smoothstep(.95,.0,y));}
     k*=1.-dim*.82;gl_FragColor=vec4(k,1.);}` })); sky.renderOrder = -2;
  const fl = new THREE.Mesh(new THREE.CircleGeometry(40, 72), new THREE.ShaderMaterial({ transparent: true, depthWrite: false, uniforms: u, vertexShader: 'varying vec2 q;void main(){q=position.xy;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}',
    fragmentShader: `uniform float t,s,dim;uniform vec3 a,b,c;varying vec2 q;void main(){float d=length(q-vec2(0.,3.));vec3 k=mix(mix(b,c,.55),b*.8,smoothstep(0.,16.,d));k+=c*.22*exp(-d*d*.02);float w=fwidth(d);for(int i=0;i<3;i++){float r=5.+float(i)*4.5;k+=mix(c,vec3(1.),.4)*.2*smoothstep(.09+w,.05,abs(d-r));}k*=1.-dim*.8;gl_FragColor=vec4(k,smoothstep(38.,14.,d));}` })); fl.rotation.x = -Math.PI / 2; fl.renderOrder = -1;
  const sh = new THREE.Mesh(new THREE.CircleGeometry(24, 40), new THREE.ShadowMaterial({ opacity: .34, color: '#0b0630' })); sh.rotation.x = -Math.PI / 2; sh.position.y = .012; sh.receiveShadow = true; sh.renderOrder = 0;
  const g = new THREE.Group(); g.add(sky, fl, sh); return { g, u };
}
/* Reflections: a small studio tinted with the hammer's own colours */
export function studio(pm, c) {
  const s = new THREE.Scene(), box = (col, k, sz, p) => { const m = new THREE.Mesh(new THREE.BoxGeometry(...sz), new THREE.MeshBasicMaterial({ color: C(col).multiplyScalar(k) })); m.position.set(...p); m.lookAt(0, 0, 0); s.add(m); };
  s.add(new THREE.Mesh(new THREE.SphereGeometry(20, 24, 16), new THREE.ShaderMaterial({ side: THREE.BackSide, uniforms: { a: { value: C(c[0]) }, b: { value: C(c[1]) }, c: { value: C(c[2]) } }, vertexShader: 'varying float y;void main(){y=normalize(position).y;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}', fragmentShader: 'uniform vec3 a,b,c;varying float y;void main(){vec3 k=mix(b*.5,mix(c,vec3(1.),.25)*.9,smoothstep(-.5,.1,y));k=mix(k,mix(a,vec3(.7,.8,1.),.35),smoothstep(.05,.7,y));gl_FragColor=vec4(k,1.);}' })));
  box('#fff6e6', 9, [7, 4, .1], [5, 9, 4]); box('#ffffff', 6, [2, 9, .1], [10, 2, -5]); box(c[2], 6, [3, 8, .1], [-10, 2, 3]); box('#dfe8ff', 5, [6, 2, .1], [-3, 5, -10]);
  const t = pm.fromScene(s, .03).texture; s.traverse(o => { o.geometry?.dispose(); o.material?.dispose(); }); return t;
}

/* Blocky player. Feet at y=0, faces -Z. */
export function player(shirt, legs) {
  const g = new THREE.Group(), M = (c, o = {}) => pop(new THREE.MeshPhysicalMaterial({ color: C(c), roughness: .5, clearcoat: .4, ...o }), '#bcd2ff', .45), skin = M('#ffcf8f'), sh = M(shirt), lg = M(legs), dk = new THREE.MeshBasicMaterial({ color: '#16142a' }), wh = M('#ffffff');
  const B = (w, h, d, m, x, y, z, r = .14) => { const k = new THREE.Mesh(new RoundedBoxGeometry(w, h, d, 3, r), m); k.position.set(x, y, z); k.castShadow = true; return k; };
  const body = new THREE.Group(); g.add(body); body.add(B(1.9, 1.95, .95, sh, 0, 2.95, 0), B(1.94, .22, .99, wh, 0, 2.32, 0, .06), B(1.15, 1.15, 1.1, skin, 0, 4.5, 0, .32));
  for (const s of [-1, 1]) { const e = new THREE.Mesh(new THREE.SphereGeometry(.09, 12, 8), dk); e.scale.set(1, 1.7, .5); e.position.set(s * .22, 4.56, -.55); body.add(e); }
  const mouth = new THREE.Mesh(new THREE.TorusGeometry(.17, .035, 6, 14, Math.PI), dk); mouth.position.set(0, 4.34, -.56); mouth.rotation.z = Math.PI; body.add(mouth);
  const L = [-1, 1].map(s => { const k = new THREE.Group(); k.position.set(s * .5, 2, 0); k.add(B(.9, 1.65, .9, lg, 0, -.85, 0), B(.94, .42, 1.1, wh, 0, -1.79, -.07, .12)); g.add(k); return k; });
  const A = [-1, 1].map(s => { const k = new THREE.Group(); k.position.set(s * 1.32, 3.6, 0); k.add(B(.72, .95, .72, sh, 0, -.4, 0), B(.66, 1.15, .66, skin, 0, -1.25, 0, .2)); body.add(k); return k; });
  const mats = [skin, sh, lg, wh], base = mats.map(m => m.color.clone());
  return { g, body, L, A, mats, sh, tint(c, k = 1, gloss) { mats.forEach((m, i) => { m.color.copy(base[i]).lerp(C(c), k); m.metalness = 0; m.roughness = gloss ? .12 : .5; m.clearcoat = gloss ? 1 : .4; }); }, shirt(c) { base[1].set(c); sh.color.set(c); } };
}
