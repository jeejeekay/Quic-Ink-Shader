#!/usr/bin/env python3
"""Compiles every program without the game and tries the notes on a small scene.
Oculus rewrites shaders before use; the parts that matter are imitated here (read from its 1.8.0
source). It is a stand-in, not Oculus itself.   needs: pip install moderngl numpy; Mesa"""
import math, pathlib, re, sys
import moderngl, numpy as np
S = pathlib.Path(__file__).resolve().parent.parent / 'shaders'
def expand(path, opts, seen=()):
    out = []
    for line in (S / path.lstrip('/')).read_text().split('\n'):
        m = re.match(r'\s*#include "(/[^"]+)"', line)
        if m:
            assert m[1] not in seen, f'{m[1]} includes itself'
            out.append(expand(m[1], opts, (*seen, m[1])))
        else:
            m = re.match(r'(?://)?#define (\w+)( \S+ // \[| *//|$)', line)
            if m and m[1] in opts: line = '' if opts[m[1]] is False else f'#define {m[1]} ' + ('' if opts[m[1]] is True else str(opts[m[1]]))
            out.append(line)
    return '\n'.join(out)
ATTR = '''in vec3 A_pos; in vec4 A_col; in vec2 A_uv; in vec2 A_lm; in vec3 A_n; uniform mat4 U_mv; uniform mat4 U_p;
vec4 U_ft() { return (U_p * U_mv) * vec4(A_pos, 1.0); }'''
SUB = {'gl_ModelViewMatrix': 'U_mv', 'gl_Vertex': 'vec4(A_pos, 1.0)', 'gl_Color': 'A_col', 'gl_Normal': 'A_n', 'gl_ProjectionMatrix': 'U_p', 'gl_MultiTexCoord0': 'vec4(A_uv, 0.0, 1.0)',
       'gl_MultiTexCoord1': 'vec4(A_lm, 0.0, 1.0)', 'gl_TextureMatrix[0]': 'mat4(1.0)', 'gl_TextureMatrix[1]': 'mat4(1.0/256.0,0,0,0, 0,1.0/256.0,0,0, 0,0,1,0, 0.03125,0.03125,0,1)', 'ftransform()': 'U_ft()'}
CREATE = '''void clrwl_computeFragment(vec4 s, out vec4 c, out vec2 l, out float ao, out vec4 o) { c = s; l = vec2(0.5); ao = 1.0; o = vec4(0.0); }'''
WEATHER = 'SNOW_LIGHT LIGHTNING STORM_SKY RAINBOW'.split()
FULL = ('final', 'composite', 'composite1')
def patch(src, name, stage):
    if name in FULL and stage == 'vsh': src = src.replace('ftransform()', 'vec4(A_pos.xy * 2.0 - 1.0, 0.0, 1.0)').replace('gl_MultiTexCoord0', 'vec4(A_pos, 1.0)')
    if name.startswith('clrwl'): # Colorwheel swaps these words for its own texture, wherever they stand
        src = re.sub(r'uniform sampler2D (tex|gtexture);', 'uniform sampler2D flw_diffuseTex;', src); src = '\n'.join(l if re.match(r'\w+ \w+\(', l) else re.sub(r'\b(tex|gtexture)\b', 'flw_diffuseTex', l) for l in src.split('\n'))
    for a, b in SUB.items(): src = re.sub(r'\b' + re.escape(a) + (r'\b' if a[-1].isalnum() else ''), lambda _: b, src)
    used = sorted(set(re.findall(r'gl_FragData\[(\d)\]', src)))
    if used: src = re.sub(r'gl_FragData\[(\d)\]', r'U_frag\1', src).replace('#version 330 compatibility', '#version 330 compatibility' + ''.join(f'\nlayout(location = {i}) out vec4 U_frag{i};' for i in used), 1)
    head = '#version 420 core\n#define IRIS_FEATURE_CUSTOM_IMAGES\n' + ''.join(f'#define MC_RENDER_STAGE_{k} {i}\n' for i, k in enumerate('NONE SKY SUNSET CUSTOM_SKY SUN MOON STARS VOID'.split())) + (ATTR if stage == 'vsh' else CREATE if name.startswith('clrwl') else '')
    return src.replace('#extension GL_ARB_shader_image_load_store : enable\n', '').replace('#version 330 compatibility', head, 1)
def strict(src, name):
    """What NVIDIA's compiler refuses although Mesa takes it: an out variable written at a place that is worked out"""
    for n in re.findall(r'^\s*(?:flat |smooth |noperspective )?out \w+ (\w+)', src, re.M):
        m = re.search(r'\b' + n + r'\s*\[\s*[a-zA-Z_][^\]]*\]\s*(\.\w+\s*)?[-+*/]?=[^=]', src)
        if m: sys.exit(f'{name}: NVIDIA refuses "{m[0]}"')
    return src
def program(ctx, world, name, opts={}):
    try: return ctx.program(*(patch(strict(expand(f'world_{world}/{name}.{e}', opts), name), name, e) for e in ('vsh', 'fsh')))
    except Exception as e: sys.exit(f'{world}/{name} {opts}: {e}')
def custom(kw):
    """Custom uniforms of shaders.properties, from the game's values in kw"""
    f = S / 'shaders.properties'; env = dict(rainStrength=0.0, frameTimeCounter=0.0, eyeAltitude=64.0, thunderStrength=0.0, biome_precipitation=1); env.update({k: v for k, v in kw.items() if isinstance(v, (int, float))}); out = {}
    env.update(sin=math.sin, cos=math.cos, sqrt=math.sqrt, clamp=lambda v, a, b: min(max(v, a), b), mix=lambda a, b, t: a + (b - a) * t, if_=lambda c, a, b: a if c else b, smooth=lambda i, v, *_: v, **{f'vec{n}': lambda *v: v for n in (2, 3, 4)})
    for how, name, e in re.findall(r'^(uniform|variable)\.\w+\.(\w+)=(.+)$', re.sub(r'(?ms)^#else$.*?^#endif$', '#endif', f.read_text()), re.M):
        env[name] = eval(re.sub(r'\bif\(', 'if_(', e), {}, env)
        if how == 'uniform': out[name] = env[name]
    return out
def put(p, **kw):
    if 'waterMapRead' in p: p['waterMapRead'].value = 15 # (two kinds of pictures may not share a place)
    if 'sunAngle' in kw: kw = {**custom(kw), **kw}
    for k, v in kw.items():
        if k in p: p[k].write(v) if isinstance(v, bytes) else setattr(p[k], 'value', v)
def main():
    ctx = moderngl.create_standalone_context(backend='egl'); n = 0; ctx.gc_mode = 'auto' # or it runs out of memory
    names = sorted({f.stem for f in (S / 'world_overworld').iterdir()})
    for w in sorted(S.glob('world_*')):
        for name in sorted({f.stem for f in w.iterdir()}):
            for o in ({}, {k: False for k in WEATHER}, {k: True for k in WEATHER}, {'LIVING_LIQUIDS': True}, *({k: False} for k in WEATHER if name in ('gbuffers_skybasic', 'gbuffers_terrain_cutout')), {'TEST_VIEW': 1}, {'TEST_VIEW': 2}, {'WATER': False}, {'WATER_SHINE': 0, 'SUN_SHINE': 0, 'WHITE_SHINE': 0, 'WATER_WASH': 0, 'WATER_EDGE': False}, {'GLOW': False, 'LAVA': True}, {'LIVING_LIQUIDS': False}, {'LAVA': True, 'WATER_EDGE': False}, {'SKY': False}, {'CLOUDS': False}, {'PLANET_SIZE': 0, 'CURVE': 0}, {'NETHER_LOOK': 2, 'END_LOOK': 2}, {'NETHER_LOOK': 3, 'END_LOOK': 3}, {'BLOCK_LIGHT': False, 'INK_EDGES': 0, 'MIST': 0}, {'INK_EDGES': 0, 'TEST_VIEW': 1}) if name in ('final', 'gbuffers_water', 'gbuffers_terrain_solid', 'gbuffers_terrain_cutout', 'gbuffers_block', 'gbuffers_entities', 'composite', 'gbuffers_skybasic', 'gbuffers_skytextured') else ({},): program(ctx, w.name[6:], name, o); n += 1
    print(n, 'programs compile')
    # scene: a row of squares at 40 blocks, looking along -z, in the game's projection
    W, H = 160, 32; near_, far = .05, 1024.; f = 1.2; asp = W / H
    P = np.array([[f/asp,0,0,0],[0,f,0,0],[0,0,(far+near_)/(near_-far),2*far*near_/(near_-far)],[0,0,-1,0]], 'f4'); I = np.eye(4, dtype='f4')
    m = lambda a: a.T.astype('f4').tobytes()
    tex = [ctx.texture((W, H), 4, dtype=t) for t in ('f1', 'f2', 'f2', 'f1')]; dep = ctx.depth_texture((W, H)); dep.compare_func = ''
    white = ctx.texture((1, 1), 4, b'\xff' * 4)
    fb = {k: ctx.framebuffer([tex[i] for i in k], dep) for k in ((0, 1, 3), (0, 3, 2), (0, 3), (0, 1, 2, 3))}
    fb[0, 1, 2, 3].use(); ctx.clear(0, 0, 0, 0, depth=1.0); ctx.enable(moderngl.DEPTH_TEST); ctx.depth_func = '<='
    D1 = []
    def square(p, i, z, block=0, plain=False, to=(0, 1, 3), alpha=1., lm=240., n=(0, 1, 0)):
        # i: place in the row, 0 to 7
        hw = z / f * asp; x0, x1 = (-1 + i / 4) * hw, (-1 + (i + 1) / 4) * hw; h = z / f
        q = np.array([[x0,-h,-z],[x1,-h,-z],[x0,h,-z],[x1,h,-z]], 'f4')
        d = {'A_pos': q, 'A_col': np.tile([1, 1, 1, alpha], (4, 1)), 'A_uv': np.full((4, 2), .5), 'A_lm': np.full((4, 2), lm), 'A_n': np.tile(n, (4, 1)), 'mc_Entity': np.tile([block, 0, 0], (4, 1))}
        put(p, sunAngle=.25, U_mv=m(I), U_p=m(P), gbufferModelViewInverse=m(I), fogStart=900., fogEnd=1000., fogShape=1, fogColor=(0, 0, 0), viewWidth=W, viewHeight=H, gbufferProjection=m(P), gbufferProjectionInverse=m(np.linalg.inv(P)), depthtex1=1, gtexture=0, flw_diffuseTex=0, lightmap=0)
        content = [(ctx.buffer(v.astype('f4').tobytes()), f'{v.shape[1]}f', k) for k, v in d.items() if k in p]
        white.use(0); D1 and D1[0].use(1); fb[to].use(); ctx.vertex_array(p, content).render(moderngl.TRIANGLE_STRIP)
    T = {k: program(ctx, 'overworld', v, {'TEST_VIEW': 1}) for k, v in dict(solid='gbuffers_terrain_solid', water='gbuffers_water', eyes='gbuffers_spidereyes', tank='gbuffers_block', create='clrwl_gbuffers', mob='gbuffers_entities').items()}
    square(T['solid'], 0, 40); square(T['solid'], 1, 40, 10010)         # block, glowing block
    square(T['solid'], 2, 40, 10010); square(T['mob'], 2, 38, lm=200.)       # mob in front of a glowing block
    square(T['mob'], 3, 40, lm=200.); put(T['eyes'], alphaTestRef=0.0001); ctx.enable(moderngl.BLEND); ctx.blend_func = moderngl.ONE, moderngl.ONE_MINUS_SRC_ALPHA
    square(T['eyes'], 3, 40, to=(0, 3)); ctx.disable(moderngl.BLEND)               # eyes on a mob
    square(T['create'], 4, 300)                                         # Create, far away
    d1 = dep.read(); dep1 = ctx.depth_texture((W, H), d1); dep1.compare_func = ''; D1.append(dep1)
    square(T['water'], 5, 40, 10001, to=(0, 3, 2), n=(0, .9, .43))                         # water over nothing
    square(T['water'], 6, 40, 5, to=(0, 3, 2))                             # glass over nothing
    pick = program(ctx, 'overworld', 'composite'); small = ctx.texture((W // 4, H // 4), 4, dtype='f2'); fs = ctx.framebuffer([small]); fs.use(); ctx.disable(moderngl.DEPTH_TEST | moderngl.BLEND)
    for i, (k, t) in enumerate(dict(colortex4=tex[1], colortex6=tex[3], depthtex1=dep1).items()): t.use(i); put(pick, **{k: i})
    put(pick, gbufferProjectionInverse=m(np.linalg.inv(P)), viewWidth=W, viewHeight=H)
    quad = lambda p: ctx.vertex_array(p, [(ctx.buffer(np.array([[0,0,0],[1,0,0],[0,1,0],[1,1,0]], 'f4').tobytes()), '3f', 'A_pos')]).render(moderngl.TRIANGLE_STRIP)
    quad(pick); lit = np.frombuffer(small.read(), 'f2').reshape(H // 4, W // 4, 4)[H // 8, 2::5, 0]
    fin = program(ctx, 'overworld', 'final', {'TEST_VIEW': 1, 'GLOW_STRENGTH': 250}); out = ctx.texture((W, H), 4); fo = ctx.framebuffer([out]); fo.use(); ctx.disable(moderngl.DEPTH_TEST)
    for i, (k, t) in enumerate(dict(colortex0=tex[0], colortex4=tex[1], colortex5=tex[2], depthtex0=dep, depthtex1=dep1).items()): t.use(i); put(fin, **{k: i})
    put(fin, gbufferProjectionInverse=m(np.linalg.inv(P)))
    ctx.vertex_array(fin, [(ctx.buffer(np.array([[0,0,0],[1,0,0],[0,1,0],[1,1,0]], 'f4').tobytes()), '3f', 'A_pos')]).render(moderngl.TRIANGLE_STRIP)
    px = np.frombuffer(out.read(), 'u1').reshape(H, W, 4)[H // 2, 10::20, :3].astype(int)
    want = dict(block=lambda c: c.min() > 200, glow=lambda c: c[0] > 200 and c[2] < 60, mob=lambda c: c[0] > 200 and c[1] < 90 and c[2] > 150, eyes=lambda c: c[0] > 200 and c[1] < 90 and c[2] > 150,
                create=lambda c: c[1] > 200 and c[0] < 120, water=lambda c: c[2] > 110 and c[0] < 60, glass=lambda c: c.min() > 100, sky=lambda c: c.max() < 40)
    bad = [f'{k} {tuple(c)}' for (k, ok), c in zip(want.items(), px) if not ok(c)]
    for k, v, ok in zip(want, lit, (lambda v: v < .01, lambda v: v > .3, lambda v: v < .01, lambda v: v > .2)): bad += [] if ok(v) else [f'light of {k} {v:.2f}']
    print('notes and light on the test scene:', 'all right' if not bad else 'WRONG ' + ', '.join(bad)); sys.exit(bool(bad))
if __name__ == '__main__': main()
