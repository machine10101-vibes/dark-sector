"""Ship the files changed from a fixed Godot 4.7 base, without a second 97 MiB blob.

Run python3 tools/web_update.py <base.pck> <new.pck> web after exporting.
Both packages must be standalone, unencrypted format 4 exports. The browser
streams only the unchanged ranges into the final buffer, in source order.
"""
import hashlib
import json
import re
import struct
import sys
from pathlib import Path


def entries(data):
    magic, version, _, _, _, flags, base, index = struct.unpack_from("<6IQQ", data)
    if magic != 0x43504447 or version != 4 or flags != 2:
        raise ValueError("Expected an unencrypted Godot format 4 pack")
    count, = struct.unpack_from("<I", data, index)
    index += 4
    for _ in range(count):
        length, = struct.unpack_from("<I", data, index)
        name = data[index+4:index+4+length]
        index += length+4
        pos, size = struct.unpack_from("<QQ", data, index)
        index += 36
        yield base+pos, size, name


def assemble(base, target):
    old = {name: (pos, size) for pos, size, name in entries(base)}
    same, edits = [], []
    literals = bytearray()
    cursor = 0
    # Imported scenes can differ by a few metadata bytes even when the
    # embedded meshes are identical. Coalesce consecutive matching blocks.
    for dest, size, name in sorted(entries(target)):
        src, old_size = old.get(name, (0, 0))
        length = (min(size, old_size)+15) & ~15
        for delta in range(0, length, 1024):
            n = min(length-delta, 1024)
            a, b = src+delta, dest+delta
            if base[a:a+n] != target[b:b+n]:
                continue
            if cursor < b:
                edits.append([len(literals), cursor, b-cursor])
                literals.extend(target[cursor:b])
            if same and same[-1][0]+same[-1][2] == a and cursor == b:
                same[-1][2] += n
            else:
                same.append([a, b, n])
            cursor = b+n
    edits.append([len(literals), cursor, len(target)-cursor])
    literals.extend(target[cursor:])
    meta = dict(base=len(base), size=len(target), same=sorted(same), edits=edits,
                digest=hashlib.sha256(target).hexdigest())
    header = json.dumps(meta, separators=(',', ':')).encode()
    return struct.pack('<I', len(header))+header+literals


def check(base, update):
    n, = struct.unpack_from('<I', update)
    meta = json.loads(update[4:4+n])
    assert len(base) == meta['base']
    output = bytearray(meta['size'])
    for source, rows in [(base, meta['same']), (update[4+n:], meta['edits'])]:
        for start, dest, count in rows:
            output[dest:dest+count] = memoryview(source)[start:start+count]
    if hashlib.sha256(output).hexdigest() != meta['digest']:
        raise ValueError("Updated game differs from the Godot export")
    print("Verified assembled game", meta['size'], meta['digest'][:16])
    return meta['digest'][:16]


if __name__ == '__main__':
    if sys.argv[1] == '--check':
        root = Path(sys.argv[2])
        key = check((root/'index.pck').read_bytes(), (root/'update.bin').read_bytes())
        assert f'pack-loader.js?v={key}' in (root/'index.html').read_text()
    else:
        original, export, root = map(Path, sys.argv[1:])
        base = original.read_bytes()
        update = assemble(base, export.read_bytes())
        key = check(base, update)
        html = (root/'index.html').read_text()
        html = re.sub(r'\s*<script src="pack-loader.js[^"]*"></script>', '', html)
        html = html.replace('<script src="index.js"></script>',
                            f'<script src="index.js"></script>\n\t\t<script src="pack-loader.js?v={key}"></script>')
        html = re.sub(r'"index.pck":\d+', f'"index.pck":{len(base)}', html)
        html = re.sub(r'index.pck\?v=[a-f0-9]+', 'index.pck?v='+hashlib.sha256(base).hexdigest()[:16], html)
        html = html.replace('engine.startGame({', '(window.startSector || engine.startGame.bind(engine))({')
        (root/'index.pck').write_bytes(base)
        (root/'update.bin').write_bytes(update)
        # GitHub's contents API truncates large binary blobs. Keep deployment
        # uploads below that limit and let pack-loader.js reassemble them.
        chunk_size = 600_000
        files = []
        for offset in range(0, len(update), chunk_size):
            name = f'update-v{key}-{offset // chunk_size:02d}.bin'
            (root/name).write_bytes(update[offset:offset + chunk_size])
            files.append(name)
        (root/'update-parts.json').write_text(json.dumps(
            {'version': key, 'bytes': len(update),
             'sha256': hashlib.sha256(update).hexdigest(), 'files': files},
            separators=(',', ':')) + '\n')
        (root/'index.html').write_text(html)
        print("Changed bytes including manifest", len(update))
