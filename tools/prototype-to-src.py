"""Copies the working copy of the game (prototypes/find-the-space) into the iPhone app's page.

src/game.html is what scripts/build-web.mjs turns into www/ for Capacitor. This:
  - drops the prototype-only head lines (doctype, charset, viewport: build-web adds its own),
  - inlines config.js as window.CONFIG and leaves the tweak panel (tune.js) out,
  - copies vendor/mocap.js, vendor/body.js and vendor/body/ to assets/ (build-web copies them into www/vendor/).
Usage, from the project root: python -I tools/prototype-to-src.py
"""
import shutil

PROTO = 'prototypes/find-the-space/'
src = open(PROTO + 'index.html', 'rb').read().decode('utf-8').replace('\r\n', '\n')
cfg = open(PROTO + 'config.js', 'rb').read().decode('utf-8').replace('\r\n', '\n')

lines = src.split('\n')
head, rest = lines[:6], lines[6:]
drop = {'<!doctype html>', '<meta charset="utf-8">',
        '<meta name="viewport" content="width=device-width,initial-scale=1,viewport-fit=cover,user-scalable=no">'}
head = [l for l in head if l not in drop and not l.startswith('<!-- PROTOTYPE') and not l.startswith('<!-- The three lines')]
body = '\n'.join(head + rest)
assert body.startswith('<title>Find the Space</title>'), body[:80]

cfg_body = '\n'.join(l for l in cfg.split('\n') if not l.startswith(('// PROTOTYPE', '// Question:', '// Date:')))
cfg_body = cfg_body.replace('// through tune.<name> (index.html); the tweak panel (tune.js) writes them back here.',
                            '// through tune.<name>. Source of truth while tuning: prototypes/find-the-space/config.js.')
inline = '<script>\n/* Tuning values (V2), copied from prototypes/find-the-space/config.js */\n' + cfg_body.strip() + '\n</script>'
for tag in ('<script src="config.js"></script>', '<script src="tune.js"></script>\n'):
    assert body.count(tag) == 1, tag
body = body.replace('<script src="config.js"></script>', inline).replace('<script src="tune.js"></script>\n', '')
body = body.replace('/* PROTOTYPE - NOT FOR PRODUCTION. Tuning values live in config.js, read live: tune.speed is CONFIG.speed.value */',
                    '/* Tuning values live in window.CONFIG above, read live: tune.speed is CONFIG.speed.value */')
assert 'PROTOTYPE' not in body, [l for l in body.split('\n') if 'PROTOTYPE' in l][:3]
open('src/game.html', 'wb').write(body.encode('utf-8'))

mocap = open(PROTO + 'vendor/mocap.js', 'rb').read().decode('utf-8').replace('// PROTOTYPE - NOT FOR PRODUCTION\n', '')
open('assets/mocap.js', 'wb').write(mocap.encode('utf-8'))
shutil.copyfile(PROTO + 'vendor/body.js', 'assets/body.js')
shutil.copytree(PROTO + 'vendor/body', 'assets/body', dirs_exist_ok=True)
print('src/game.html', len(body), 'chars; assets/mocap.js', len(mocap), 'chars')
