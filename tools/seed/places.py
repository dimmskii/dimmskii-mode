"""Where the seed scripts write, so none of them has to be told (docs/setup.md, docs/editor.md):

- rules and facts: the owning resource's config folder (dimmskii-radio/config ...);
- placement data: Lua tables in a folder of their own outside the repository, which
  tools/convert/to_maps.lua turns into [data]/dimmskii-data-*/*.map, where they live.

Each script's last argument can still name another folder.
"""
import os
import sys
import tempfile

DIMMSKII = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))


def source(doc):
    """The script's first argument (the GTA: San Andreas folder, usually); its usage when there's none."""
    if len(sys.argv) < 2 or sys.argv[1].startswith("-"):
        sys.exit(doc)
    if not os.path.exists(sys.argv[1]):
        sys.exit("No such file or folder: " + sys.argv[1])
    return sys.argv[1]


def config(resource):
    """The folder for generated config: <resource>/config, or the second argument."""
    out = sys.argv[2] if len(sys.argv) > 2 else os.path.join(DIMMSKII, resource, "config")
    os.makedirs(out, exist_ok=True)
    return out


def tables():
    """The folder for placement tables: dimmskii-seed in the system's temporary folder, or the second argument."""
    out = sys.argv[2] if len(sys.argv) > 2 else os.path.join(tempfile.gettempdir(), "dimmskii-seed")
    os.makedirs(out, exist_ok=True)
    return out


def to_maps(out, *datasets):
    """Says how to put placement tables into the maps."""
    print("Wrote to %s. Next, from the [dimmskii] folder (it replaces what the map has, hand edits included):" % out)
    print('  lua5.1 tools/convert/to_maps.lua --from "%s" %s' % (out, " ".join(datasets)))
