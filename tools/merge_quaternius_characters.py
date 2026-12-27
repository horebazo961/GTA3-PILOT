"""Fusiona personajes Quaternius CC0 (cabeza base + outfit Legacy + pelo) en un unico glTF.

Uso (desde la raiz del repo):
  python tools/merge_quaternius_characters.py assets/characters/quaternius/source assets/characters/quaternius

- Base: Universal Base Characters [Standard] (Superhero_Male/Female_FullBody.gltf).
- Outfits: Modular Character Outfits - Fantasy [Standard], export Legacy (compatible con
  Universal Base Characters): Male/Female Peasant y Ranger.
- Pelo: Hairstyles "Rigged to Head Bone" del pack de personajes base.
- Solo se conservan los triangulos de la cabeza y cuello de la malla base (peso
  Head+neck_01 > 0.5); el resto del cuerpo lo aporta el outfit.
- Las texturas se comparten en <out_dir>/textures y se referencian como ../textures/<x>.png.
"""
import copy
import json
import os
import struct
import sys

COMP_SIZE = {5120: 1, 5121: 1, 5122: 2, 5123: 2, 5125: 4, 5126: 4}
COMP_FMT = {5120: "b", 5121: "B", 5122: "h", 5123: "H", 5125: "I", 5126: "f"}
NCOMP = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}

KEEP_ATTRS = ["POSITION", "NORMAL", "TANGENT", "TEXCOORD_0", "TEXCOORD_1", "JOINTS_0", "WEIGHTS_0"]

# Nombres de imagen que referencia cada glTF -> archivo real de textura.
# (El glTF "Godot - UE" del pack base referencia *_png.png para los normales de ojos/pelo,
#  que no existen en el ZIP; se corrigen al nombre real.)
URI_FIX = {
    "T_Hair_1_Normal_png.png": "T_Hair_1_Normal.png",
    "T_Eye_Normal_png.png": "T_Eye_Normal.png",
}


def load_gltf(path):
    with open(path, encoding="utf-8") as f:
        j = json.load(f)
    with open(path[:-5] + ".bin", "rb") as f:
        b = f.read()
    return j, b


def read_acc(j, bin_, idx):
    a = j["accessors"][idx]
    bv = j["bufferViews"][a["bufferView"]]
    cs = COMP_SIZE[a["componentType"]]
    nc = NCOMP[a["type"]]
    fmt = COMP_FMT[a["componentType"]]
    start = bv.get("byteOffset", 0) + a.get("byteOffset", 0)
    stride = bv.get("byteStride") or cs * nc
    n = a["count"]
    out = []
    for i in range(n):
        v = struct.unpack_from("<" + fmt * nc, bin_, start + i * stride)
        out.append(v if nc > 1 else v[0])
    return out


class Builder:
    def __init__(self):
        self.j = {
            "asset": {"version": "2.0", "generator": "GTA3-PILOT merge_characters (Quaternius CC0)"},
            "scene": 0,
            "scenes": [],
            "nodes": [],
            "meshes": [],
            "accessors": [],
            "bufferViews": [],
            "materials": [],
            "textures": [],
            "images": [],
            "samplers": [{"magFilter": 9729, "minFilter": 9987, "wrapS": 10497, "wrapT": 10497}],
            "skins": [],
            "buffers": [{"byteLength": 0}],
        }
        self.bin = bytearray()
        self._tex_by_uri = {}
        self._mat_by_key = {}

    def add_view(self, data, target=None, stride=None):
        while len(self.bin) % 4:
            self.bin.append(0)
        off = len(self.bin)
        self.bin += data
        bv = {"buffer": 0, "byteOffset": off, "byteLength": len(data)}
        if target is not None:
            bv["target"] = target
        if stride is not None:
            bv["byteStride"] = stride
        self.j["bufferViews"].append(bv)
        return len(self.j["bufferViews"]) - 1

    def copy_accessor(self, src_j, src_bin, idx):
        a = src_j["accessors"][idx]
        bv = src_j["bufferViews"][a["bufferView"]]
        cs = COMP_SIZE[a["componentType"]]
        nc = NCOMP[a["type"]]
        elem = cs * nc
        start = bv.get("byteOffset", 0) + a.get("byteOffset", 0)
        stride = bv.get("byteStride") or elem
        data = src_bin[start:start + (a["count"] - 1) * stride + elem]
        if a["count"] == 0:
            data = b""
        na = copy.deepcopy(a)
        na.pop("byteOffset", None)
        na["bufferView"] = self.add_view(data, bv.get("target"), bv.get("byteStride"))
        self.j["accessors"].append(na)
        return len(self.j["accessors"]) - 1

    def add_array(self, values, ctype, atype, target, normalized=False, minmax=False):
        fmt = COMP_FMT[ctype]
        nc = NCOMP[atype]
        if nc == 1:
            data = struct.pack("<" + fmt * len(values), *values)
        else:
            flat = [x for v in values for x in v]
            data = struct.pack("<" + fmt * len(flat), *flat)
        nv = self.add_view(data, target)
        acc = {"bufferView": nv, "componentType": ctype, "count": len(values), "type": atype}
        if normalized:
            acc["normalized"] = True
        if minmax:
            if nc == 1:
                acc["min"] = [min(values)]
                acc["max"] = [max(values)]
            else:
                acc["min"] = [min(v[i] for v in values) for i in range(nc)]
                acc["max"] = [max(v[i] for v in values) for i in range(nc)]
        self.j["accessors"].append(acc)
        return len(self.j["accessors"]) - 1

    def tex_index(self, uri):
        if uri not in self._tex_by_uri:
            img_idx = len(self.j["images"])
            self.j["images"].append({"uri": uri})
            tex_idx = len(self.j["textures"])
            self.j["textures"].append({"source": img_idx, "sampler": 0})
            self._tex_by_uri[uri] = tex_idx
        return self._tex_by_uri[uri]

    def add_material(self, src_j, mat_idx):
        src = src_j["materials"][mat_idx]
        name = src.get("name", "mat%d" % mat_idx)
        if name in self._mat_by_key:
            return self._mat_by_key[name]
        mat = copy.deepcopy(src)
        for key in ["normalTexture", "occlusionTexture", "emissiveTexture"]:
            if key in mat and "index" in mat[key]:
                mat[key]["index"] = self._map_tex(src_j, mat[key]["index"])
        pbr = mat.get("pbrMetallicRoughness", {})
        for key in ["baseColorTexture", "metallicRoughnessTexture"]:
            if key in pbr and "index" in pbr[key]:
                pbr[key]["index"] = self._map_tex(src_j, pbr[key]["index"])
        idx = len(self.j["materials"])
        self.j["materials"].append(mat)
        self._mat_by_key[name] = idx
        return idx

    def _map_tex(self, src_j, tex_idx):
        img_idx = src_j["textures"][tex_idx]["source"]
        uri = src_j["images"][img_idx]["uri"]
        uri = URI_FIX.get(uri, uri)
        return self.tex_index("../textures/" + uri)

    def copy_primitive(self, src_j, src_bin, prim, mat_idx, drop_colors=True):
        np = {"attributes": {}, "mode": prim.get("mode", 4)}
        for k, v in prim["attributes"].items():
            if drop_colors and k.startswith("COLOR"):
                continue
            if k not in KEEP_ATTRS:
                continue
            np["attributes"][k] = self.copy_accessor(src_j, src_bin, v)
        if "indices" in prim:
            np["indices"] = self.copy_accessor(src_j, src_bin, prim["indices"])
        np["material"] = mat_idx
        return np

    def add_mesh_from(self, src_j, src_bin, mesh_idx, mat_remap=None, node_name=None):
        src_mesh = src_j["meshes"][mesh_idx]
        prims = []
        for p in src_mesh["primitives"]:
            m = p.get("material", 0)
            if mat_remap is not None:
                m = mat_remap(m, p)
            prims.append(self.copy_primitive(src_j, src_bin, p, self.add_material(src_j, m)))
        mesh = {"name": node_name or src_mesh.get("name", "mesh"), "primitives": prims}
        self.j["meshes"].append(mesh)
        return len(self.j["meshes"]) - 1

    def finish(self, path, name):
        while len(self.bin) % 4:
            self.bin.append(0)
        self.j["buffers"][0]["byteLength"] = len(self.bin)
        self.j["buffers"][0]["uri"] = name + ".bin"
        with open(os.path.join(os.path.dirname(path), name + ".bin"), "wb") as f:
            f.write(self.bin)
        with open(path, "w", encoding="utf-8") as f:
            json.dump(self.j, f, separators=(",", ":"))
        return len(self.bin)


def build_head_mesh(builder, base_j, base_bin, body_mesh_idx, bone_names, material_idx):
    """Crea una malla solo de cabeza+cuello a partir de la malla FullBody base."""
    head_idx = bone_names.index("Head")
    neck_idx = bone_names.index("neck_01")
    prim = base_j["meshes"][body_mesh_idx]["primitives"][0]
    attrs = prim["attributes"]
    J = read_acc(base_j, base_bin, attrs["JOINTS_0"])
    W = read_acc(base_j, base_bin, attrs["WEIGHTS_0"])
    idx = read_acc(base_j, base_bin, prim["indices"])

    keep_vert = []
    for k in range(len(J)):
        w = sum(W[k][q] for q in range(4) if J[k][q] in (head_idx, neck_idx))
        keep_vert.append(w > 0.5)

    tris = []
    for t in range(0, len(idx), 3):
        a, b, c = idx[t], idx[t + 1], idx[t + 2]
        if keep_vert[a] and keep_vert[b] and keep_vert[c]:
            tris.append((a, b, c))
    remap = {}
    order = []
    for tri in tris:
        for old in tri:
            if old not in remap:
                remap[old] = len(order)
                order.append(old)
    new_idx = [remap[v] for tri in tris for v in tri]
    pos = read_acc(base_j, base_bin, attrs["POSITION"])
    nor = read_acc(base_j, base_bin, attrs["NORMAL"])
    uv = read_acc(base_j, base_bin, attrs["TEXCOORD_0"])
    npos = [pos[v] for v in order]
    nnor = [nor[v] for v in order]
    nuv = [uv[v] for v in order]
    nJ = [J[v] for v in order]
    nW = [W[v] for v in order]

    # tipos originales
    ja = base_j["accessors"][attrs["JOINTS_0"]]
    wa = base_j["accessors"][attrs["WEIGHTS_0"]]
    ia = base_j["accessors"][prim["indices"]]
    ua = base_j["accessors"][attrs["TEXCOORD_0"]]
    pa = base_j["accessors"][attrs["POSITION"]]
    na = base_j["accessors"][attrs["NORMAL"]]

    np = {"attributes": {}, "mode": 4}
    np["attributes"]["POSITION"] = builder.add_array(npos, 5126, "VEC3", 34962, minmax=True)
    np["attributes"]["NORMAL"] = builder.add_array(nnor, 5126, "VEC3", 34962)
    np["attributes"]["TEXCOORD_0"] = builder.add_array(nuv, ua["componentType"], "VEC2", 34962, ua.get("normalized", False))
    np["attributes"]["JOINTS_0"] = builder.add_array(nJ, ja["componentType"], "VEC4", 34962, ja.get("normalized", False))
    np["attributes"]["WEIGHTS_0"] = builder.add_array(nW, wa["componentType"], "VEC4", 34962, wa.get("normalized", False))
    if len(order) < 65535:
        np["indices"] = builder.add_array(new_idx, 5123, "SCALAR", 34963)
    else:
        np["indices"] = builder.add_array(new_idx, 5125, "SCALAR", 34963)
    np["material"] = material_idx
    builder.j["meshes"].append({"name": "Base_Head", "primitives": [np]})
    return len(builder.j["meshes"]) - 1, len(order), len(tris)


def build_character(src_dir, out_dir, name, gender, outfit, hair=None, head_thr_note=""):
    base_path = os.path.join(src_dir, "base", "Superhero_%s_FullBody.gltf" % gender)
    base_j, base_bin = load_gltf(base_path)
    outfit_j, outfit_bin = load_gltf(os.path.join(src_dir, "outfit", outfit + ".gltf"))
    hair_j = hair_bin = None
    if hair:
        hair_j, hair_bin = load_gltf(os.path.join(src_dir, "hair", hair + ".gltf"))

    bone_names = [base_j["nodes"][i]["name"] for i in base_j["skins"][0]["joints"]]
    for label, j in [("outfit", outfit_j)] + ([("hair", hair_j)] if hair_j else []):
        jb = [j["nodes"][i]["name"] for i in j["skins"][0]["joints"]]
        if jb != bone_names:
            raise SystemExit("%s: el orden de huesos de %s no coincide con la base" % (name, label))

    b = Builder()
    arm_idx = base_j["scenes"][0]["nodes"][0]
    arm = base_j["nodes"][arm_idx]
    if arm.get("name") != "Armature":
        raise SystemExit("raiz inesperada: %s" % arm.get("name"))

    # localizar nodos de malla base
    base_mesh_nodes = {}
    for ci in arm.get("children", []):
        n = base_j["nodes"][ci]
        if "mesh" in n:
            base_mesh_nodes[n["name"]] = ci
    body_node_name = "SuperHero_Male" if gender == "Male" else "Superhero_Female"
    if body_node_name not in base_mesh_nodes:
        raise SystemExit("no encuentro nodo de cuerpo %s en %s" % (body_node_name, list(base_mesh_nodes)))

    # nodos y skin base
    out_nodes = copy.deepcopy(base_j["nodes"])
    skin = copy.deepcopy(base_j["skins"][0])
    skin["inverseBindMatrices"] = b.copy_accessor(base_j, base_bin, skin["inverseBindMatrices"])
    b.j["skins"].append(skin)

    # mallas base: cejas, ojos y cabeza filtrada
    new_children = []
    for nname, old_idx in base_mesh_nodes.items():
        old_node = base_j["nodes"][old_idx]
        old_mesh = base_j["meshes"][old_node["mesh"]]
        mat = base_j["materials"][old_mesh["primitives"][0].get("material", 0)]
        if nname == body_node_name:
            # material del cuerpo (piel)
            src_mat_idx = old_mesh["primitives"][0]["material"]
            head_mat = b.add_material(base_j, src_mat_idx)
            head_mesh, nv, nt = build_head_mesh(b, base_j, base_bin, old_node["mesh"], bone_names, head_mat)
            out_nodes[old_idx]["mesh"] = head_mesh
            out_nodes[old_idx]["name"] = "Base_Head"
            new_children.append(old_idx)
            print("  [%s] cabeza: %d verts, %d tris" % (name, nv, nt))
        else:
            mi = b.add_mesh_from(base_j, base_bin, old_node["mesh"], node_name=nname)
            out_nodes[old_idx]["mesh"] = mi
            new_children.append(old_idx)

    # outfit
    o_arm = outfit_j["nodes"][outfit_j["scenes"][0]["nodes"][0]]
    outfit_count = 0
    for ci in o_arm.get("children", []):
        n = outfit_j["nodes"][ci]
        if "mesh" not in n:
            continue
        mi = b.add_mesh_from(outfit_j, outfit_bin, n["mesh"], node_name=n["name"])
        out_nodes.append({"name": n["name"], "mesh": mi, "skin": 0})
        new_children.append(len(out_nodes) - 1)
        outfit_count += 1

    # pelo
    hair_count = 0
    if hair_j:
        h_arm = hair_j["nodes"][hair_j["scenes"][0]["nodes"][0]]
        for ci in h_arm.get("children", []):
            n = hair_j["nodes"][ci]
            if "mesh" not in n:
                continue
            mi = b.add_mesh_from(hair_j, hair_bin, n["mesh"], node_name=n["name"])
            out_nodes.append({"name": n["name"], "mesh": mi, "skin": 0})
            new_children.append(len(out_nodes) - 1)
            hair_count += 1

    # nodo raiz de huesos
    root_node = [ci for ci in arm.get("children", []) if base_j["nodes"][ci].get("name") == "root"][0]
    new_children.append(root_node)
    out_nodes[arm_idx]["children"] = new_children
    b.j["nodes"] = out_nodes
    b.j["scenes"] = [{"name": name, "nodes": [arm_idx]}]

    os.makedirs(os.path.join(out_dir, "characters"), exist_ok=True)
    path = os.path.join(out_dir, "characters", name + ".gltf")
    size = b.finish(path, name)
    print("OK %-22s bin=%.2f MB  piezas outfit=%d pelo=%d  nodos=%d mallas=%d mats=%d tex=%d" % (
        name, size / 1048576.0, outfit_count, hair_count, len(b.j["nodes"]), len(b.j["meshes"]),
        len(b.j["materials"]), len(b.j["images"])))


if __name__ == "__main__":
    src_dir, out_dir = sys.argv[1], sys.argv[2]
    os.makedirs(out_dir, exist_ok=True)
    build_character(src_dir, out_dir, "survivor_male_ranger", "Male", "Male_Ranger", None)
    build_character(src_dir, out_dir, "bandit_male_peasant", "Male", "Male_Peasant", "Hair_SimpleParted")
    build_character(src_dir, out_dir, "bandit_female_peasant", "Female", "Female_Peasant", "Hair_Buns")

