"""Converts Quaternius' Universal Base Characters (CC0) into vendor/body.js for the game.

Reads the male full body glTF (with its .bin) plus two hairstyles rigged to the head bone, and
writes one plain script (window.BODY): bones with their rest transforms, inverse bind matrices,
and for each mesh its positions, normals, UVs, skin indices and weights, so the game builds the
skinned meshes itself with no glTF loader. Textures are shrunk separately (tools/body-textures.ps1).
Usage: python -I tools/body-convert.py <Base Characters/Godot - UE dir> <Hairstyles/Rigged to Head Bone/glTF dir> <out.js>
"""
import sys, json, struct, base64, os

FMT = {5120: 'b', 5121: 'B', 5122: 'h', 5123: 'H', 5125: 'I', 5126: 'f'}
N = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4, 'MAT4': 16}


def load(path):
    j = json.load(open(path, encoding='utf-8'))
    B = open(os.path.join(os.path.dirname(path), j['buffers'][0]['uri']), 'rb').read()

    def acc(i):
        a = j['accessors'][i]; v = j['bufferViews'][a['bufferView']]
        f = FMT[a['componentType']]; n = N[a['type']]; size = struct.calcsize(f)
        stride = v.get('byteStride', size * n); off = v.get('byteOffset', 0) + a.get('byteOffset', 0)
        out = [struct.unpack_from('<' + f * n, B, off + k * stride) for k in range(a['count'])]
        if a.get('normalized') and f in 'BH':
            m = 255.0 if f == 'B' else 65535.0
            out = [tuple(x / m for x in r) for r in out]
        return out
    return j, acc


def b64(fmt, arr):
    return base64.b64encode(struct.pack('<' + fmt * len(arr), *arr)).decode()


bodyDir, hairDir, out = sys.argv[1], sys.argv[2], sys.argv[3]
j, acc = load(os.path.join(bodyDir, 'Superhero_Male_FullBody.gltf'))
nodes = j['nodes']; skin = j['skins'][0]; joints = skin['joints']
parent = {}
for i, n in enumerate(nodes):
    for c in n.get('children', []):
        parent[c] = i
jidx = {ji: k for k, ji in enumerate(joints)}
bones = []
for ji in joints:
    p = parent.get(ji)
    bones.append({'n': nodes[ji]['name'], 'p': jidx.get(p, -1), 't': nodes[ji].get('translation', [0, 0, 0]),
                  'r': nodes[ji].get('rotation', [0, 0, 0, 1]), 's': nodes[ji].get('scale', [1, 1, 1])})
ibm = [v for m in acc(skin['inverseBindMatrices']) for v in m]


def mesh_data(j, acc, mesh, remap):
    out = []
    for prim in mesh['primitives']:
        at = prim['attributes']
        P = acc(at['POSITION']); Nn = acc(at['NORMAL']); UV = acc(at['TEXCOORD_0'])
        J = acc(at['JOINTS_0']); W = acc(at['WEIGHTS_0']); I = [i[0] for i in acc(prim['indices'])]
        mat = j['materials'][prim['material']]['name'] if 'material' in prim else ''
        out.append({'mat': mat, 'pos': b64('f', [c for p in P for c in p]), 'nor': b64('f', [c for p in Nn for c in p]),
                    'uv': b64('f', [c for p in UV for c in p]), 'si': b64('B', [remap(a) for jj in J for a in jj]),
                    'sw': b64('f', [c for w in W for c in w]), 'idx': b64('H', I), 'n': len(P),
                    'ymin': min(p[1] for p in P), 'ymax': max(p[1] for p in P)})
    return out


meshes = {}
for m in j['meshes']:
    for d in mesh_data(j, acc, m, lambda a: a):
        meshes[d['mat']] = d
# Hairstyles: their skin names the head bone; map their joints onto ours by name
names = {b['n']: k for k, b in enumerate(bones)}
for hair in ('Hair_SimpleParted', 'Hair_Buzzed', 'Eyebrows_Regular'):
    hj, hacc = load(os.path.join(hairDir, hair + '.gltf'))
    hjoints = hj['skins'][0]['joints']
    remap = lambda a, hj=hj, hjoints=hjoints: names[hj['nodes'][hjoints[a]]['name']]
    for m in hj['meshes']:
        d = mesh_data(hj, hacc, m, remap)[0]
        meshes[hair] = d

data = {'license': 'CC0 1.0, Universal Base Characters by Quaternius', 'bones': bones, 'ibm': b64('f', ibm), 'meshes': meshes}
with open(out, 'w', encoding='utf-8') as f:
    f.write('// Player body: Universal Base Characters (Superhero male) by Quaternius, CC0 1.0.\n'
            '// Made by tools/body-convert.py; do not edit by hand.\nwindow.BODY=' + json.dumps(data, separators=(',', ':')) + ';\n')
print('bones', len(bones), {k: (v['n'], round(v['ymin'], 2), round(v['ymax'], 2)) for k, v in meshes.items()})
