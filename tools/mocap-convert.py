"""Converts Quaternius' Universal Animation Library glTF (CC0) into vendor/mocap.js.

Keeps the body bones (no fingers) and the clips the game uses (the game retargets them onto its own
players, so the mannequin mesh is left out), and writes them as
one plain script (window.MOCAP) so the game loads them offline with no glTF loader.
Usage: python -I tools/mocap-convert.py <AnimationLibrary_Godot_Standard.glb> <out.js>
"""
import sys, json, struct, base64

KEEP = ['Idle_Loop', 'Walk_Loop', 'Jog_Fwd_Loop', 'Sprint_Loop', 'Dance_Loop', 'Hit_Chest',
        'Jump_Start', 'Jump_Land', 'Roll', 'Crouch_Idle_Loop']
FMT = {5120: 'b', 5121: 'B', 5122: 'h', 5123: 'H', 5125: 'I', 5126: 'f'}
N = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4, 'MAT4': 16}

src, out = sys.argv[1], sys.argv[2]
b = open(src, 'rb').read()
jl = struct.unpack('<I', b[12:16])[0]
j = json.loads(b[20:20 + jl])
bin0 = 20 + jl + 8
B = b[bin0:]

def acc(i):
    a = j['accessors'][i]; v = j['bufferViews'][a['bufferView']]
    f = FMT[a['componentType']]; n = N[a['type']]; cnt = a['count']
    size = struct.calcsize(f); stride = v.get('byteStride', size * n)
    off = v.get('byteOffset', 0) + a.get('byteOffset', 0)
    res = []
    for k in range(cnt):
        res.append(struct.unpack_from('<' + f * n, B, off + k * stride))
    if a.get('normalized') and f in 'BH':
        m = 255.0 if f == 'B' else 65535.0
        res = [tuple(x / m for x in r) for r in res]
    return res

nodes = j['nodes']
skin = j['skins'][0]
joints = skin['joints']
parent = {}
for i, n in enumerate(nodes):
    for c in n.get('children', []):
        parent[c] = i
rootN = next(i for i, n in enumerate(nodes) if n['name'] == 'root')  # Y-up turn of the rig, not a skin joint
keepJ = ([] if rootN in joints else [rootN]) + [ji for ji in joints if not any(s in nodes[ji]['name'] for s in ('f_', 'thumb'))]
idx = {ji: k for k, ji in enumerate(keepJ)}

def keptParent(ji):
    p = parent.get(ji)
    while p is not None and p not in idx:
        p = parent.get(p)
    return idx.get(p, -1)

ibmAll = acc(skin['inverseBindMatrices'])
ibmOf = dict(zip(joints, ibmAll))
ident = (1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1)
ibm = [v for ji in keepJ for v in ibmOf.get(ji, ident)]
bones = [{'n': nodes[ji]['name'].replace('DEF-', ''), 'p': keptParent(ji),
          't': nodes[ji].get('translation', [0, 0, 0]), 'r': nodes[ji].get('rotation', [0, 0, 0, 1]),
          's': nodes[ji].get('scale', [1, 1, 1])} for ji in keepJ]

# Region of each vertex from its strongest bone: 0 skin, 1 shirt, 2 shorts, 3 socks, 4 boots, 5 head/hair
REG = {'head': 5, 'neck': 0, 'shoulder': 1, 'upper_arm': 1, 'forearm': 0, 'hand': 0, 'spine': 1, 'hips': 2,
       'thigh': 2, 'shin': 3, 'foot': 4, 'toe': 4}
def region(name):
    for k, v in REG.items():
        if k in name:
            return v
    return 0

pos, nor, si, sw, reg, ind = [], [], [], [], [], []
base = 0
for prim in j['meshes'][0]['primitives']:
    at = prim['attributes']
    P = acc(at['POSITION']); Nn = acc(at['NORMAL']); J = acc(at['JOINTS_0']); W = acc(at['WEIGHTS_0'])
    for p_, n_, jj, ww in zip(P, Nn, J, W):
        pos += p_; nor += n_
        # remap finger weights onto the hand they hang from
        js, ws = [], []
        for a_, w_ in zip(jj, ww):
            g = joints[a_]
            while g not in idx:
                g = parent[g]
            js.append(idx[g]); ws.append(w_)
        si += js; sw += ws
        top = js[max(range(4), key=lambda q: ws[q])]
        reg.append(region(bones[top]['n']))
    I = acc(prim['indices'])
    ind += [i[0] + base for i in I]
    base += len(P)

ys = pos[1::3]
height = max(ys) - min(ys)

def b64(fmt, arr):
    return base64.b64encode(struct.pack('<' + fmt * len(arr), *arr)).decode()

clips = []
for an in j['animations']:
    if an['name'] not in KEEP:
        continue
    tracks = []; dur = 0
    for ch in an['channels']:
        node = ch['target'].get('node'); path = ch['target']['path']
        if node not in idx:
            continue
        if node == rootN or (path == 'translation' and nodes[node]['name'] != 'DEF-hips'):
            continue
        if path == 'scale':
            continue
        smp = an['samplers'][ch['sampler']]
        t = [x[0] for x in acc(smp['input'])]; v = [c for r in acc(smp['output']) for c in r]
        dur = max(dur, t[-1])
        tracks.append({'b': idx[node], 'p': 'q' if path == 'rotation' else 't', 't': b64('f', t), 'v': b64('f', v)})
    clips.append({'n': an['name'], 'd': dur, 'k': tracks})

# The game keeps its own players and only borrows the motion: bones and clips, no mesh.
for bn in bones:
    bn['n'] = bn['n'].replace('.', '_')
data = {'license': 'CC0 1.0, Universal Animation Library by Quaternius', 'h': height, 'bones': bones, 'clips': clips}
with open(out, 'w', encoding='utf-8') as f:
    f.write('// PROTOTYPE - NOT FOR PRODUCTION\n// Mannequin and motion-capture clips: Universal Animation Library by Quaternius, CC0 1.0.\n'
            '// Made by tools/mocap-convert.py; do not edit by hand.\nwindow.MOCAP=' + json.dumps(data, separators=(',', ':')) + ';\n')
print('bones', len(bones), 'verts', base, 'tris', len(ind) // 3, 'height', round(height, 3), 'clips', [c['n'] for c in clips])
