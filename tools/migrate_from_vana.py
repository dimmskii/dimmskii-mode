#!/usr/bin/env python3
"""Once, after updating a server from Project Vana to Dimmskii Mode (docs/setup.md): the resources went
from vana-* to dimmskii-*, and what a server keeps under the old names moves along. Nothing is lost
without it, but players would start over and the server would ask for its permissions again.

  python3 tools/migrate_from_vana.py        (Windows: py tools\\migrate_from_vana.py)

Stop the server first: it writes its files back when it stops. Python 3, nothing to install. Running it
again does no harm. It moves or updates:
  - the players' and vehicles' databases, and the files copied from your GTA:SA;
  - mtaserver.conf, acl.xml, settings.xml and the Map Editor's editor.conf and editor_acl.xml, after
    copying each to backups/before-dimmskii/;
  - the [vana] folder itself, to [dimmskii].
"""
import os
import re
import shutil
import socket
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from setup_gamefiles import GROUP, move_old  # noqa: E402

DATABASES = [("vana-player/players.db", "dimmskii-player/players.db"), ("vana-vehicles/vehicles.db", "dimmskii-vehicles/vehicles.db")]
COMMANDS = (("set", "gamesettings"), ("debug", "debug"), ("status", "status"))  # /vanaset is /gamesettings ...
CONFIGS = ("mtaserver.conf", "acl.xml", "settings.xml", "editor.conf", "editor_acl.xml")


def server_folder():
    """mods/deathmatch: the resources folder's parent, however deep the group is in it."""
    path = GROUP
    while os.path.dirname(path) != path:
        path = os.path.dirname(path)
        if os.path.isfile(os.path.join(path, "mtaserver.conf")):
            return path
    sys.exit("No mtaserver.conf above %s: run this from the copy inside the server's resources folder." % GROUP)


def read(path):
    with open(path, "rb") as f:
        return f.read().decode("utf-8", "surrogateescape")


def write(path, text):
    with open(path, "wb") as f:
        f.write(text.encode("utf-8", "surrogateescape"))


def check_stopped(server):
    """The server's HTTP port answers while it runs."""
    port = re.search(r"<httpport>\s*(\d+)\s*</httpport>", read(os.path.join(server, "mtaserver.conf")))
    if port:
        try:
            socket.create_connection(("127.0.0.1", int(port.group(1))), 1).close()
        except OSError:
            return
        sys.exit("The server is running (port %s answers): stop it first, then run this again." % port.group(1))


def rename(text):
    """The old names in a config: vana-lib, resource.vana-lib, command.vanaset ..."""
    for old, new in COMMANDS:
        text = re.sub(r"\bcommand\.(?:vana|dimmskii)%s\b" % old, "command." + new, text)
    return re.sub(r"(?<![A-Za-z])vana(?=[-:])", "dimmskii", text)


def new_conf(text):
    text = re.sub(r'src="vana-gametextures"', 'src="vana-retaildata"', text)
    text = rename(text)
    # A list from before dimmskii-retaildata has none: right after dimmskii-lib.
    if 'src="dimmskii-lib"' in text and 'src="dimmskii-retaildata"' not in text:
        text = re.sub(r'([ \t]*)(<resource src="dimmskii-lib"[^>]*>)(\r?\n)',
                      r'\1\2\3\1<resource src="dimmskii-retaildata" startup="1" protected="0" />\3', text, count=1)
    # Once each, if both names were there.
    seen, out = set(), []
    for line in text.splitlines(keepends=True):
        m = re.search(r'<resource src="(dimmskii-[^"]+)"', line)
        if m and m.group(1) in seen:
            continue
        if m:
            seen.add(m.group(1))
        out.append(line)
    return "".join(out)


def new_acl(text):
    # Started once under the new names already: those requests aren't answered, the old ones are.
    for name in re.findall(r'<group name="autoGroup_vana-([^"]+)"', text):
        for kind, prefix in (("group", "autoGroup"), ("acl", "autoACL")):
            text = re.sub(r'[ \t]*<%s name="%s_dimmskii-%s">.*?</%s>\r?\n' % (kind, prefix, re.escape(name), kind), "", text, flags=re.S)
    for old, new in COMMANDS:
        if re.search(r'"command\.(?:vana|dimmskii)%s"' % old, text):
            text = re.sub(r'[ \t]*<right name="command\.%s"[^>]*?(/>|></right>)\r?\n' % new, "", text)
    return rename(text)


def new_settings(text):
    """Also: our settings are public now ("*"). They were saved as private ("@"), which nothing but their
    own resource could read."""
    return re.sub(r'name="@(dimmskii-(?!core\.debug)[^"]+)"', r'name="*\1"', rename(text))


def update_configs(server):
    backup = os.path.join(server, "backups", "before-dimmskii")
    for name in CONFIGS:
        path = os.path.join(server, name)
        if not os.path.isfile(path):
            continue
        old = read(path)
        new = {"mtaserver.conf": new_conf, "acl.xml": new_acl, "settings.xml": new_settings}.get(name, rename)(old)
        if new == old:
            continue
        os.makedirs(backup, exist_ok=True)
        if not os.path.exists(os.path.join(backup, name)):
            shutil.copy2(path, os.path.join(backup, name))
        write(path, new)
        print("Updated %s (the old one is in backups/before-dimmskii)" % name)


def move_databases():
    for old, new in DATABASES:
        src, dst = os.path.join(GROUP, *old.split("/")), os.path.join(GROUP, *new.split("/"))
        if not os.path.isfile(src):
            continue
        if os.path.exists(dst):
            # The server ran under the new name before this: that one is new, the old one has the progress.
            aside = dst + ".before-migration"
            while os.path.exists(aside):
                aside += "x"
            os.rename(dst, aside)
            print("%s was there already (the server ran before this script): kept as %s" % (new, os.path.basename(aside)))
        os.makedirs(os.path.dirname(dst), exist_ok=True)
        shutil.move(src, dst)
        print("Moved %s to %s" % (old, new))


def clean_up(server):
    """Old resource folders with nothing left in them, and their copies in the server's cache."""
    left = []
    for name in sorted(os.listdir(GROUP)):
        folder = os.path.join(GROUP, name)
        if not name.startswith("vana-") or not os.path.isdir(folder):
            continue
        for base, _, _ in os.walk(folder, topdown=False):
            try:
                os.rmdir(base)
            except OSError:
                pass
        if os.path.isdir(folder):
            left += [os.path.relpath(os.path.join(b, f), GROUP) for b, _, fs in os.walk(folder) for f in fs]
    cache = os.path.join(server, "resource-cache", "http-client-files")
    for name in os.listdir(cache) if os.path.isdir(cache) else ():
        if name.startswith("vana-"):
            shutil.rmtree(os.path.join(cache, name), ignore_errors=True)
    if left:
        print("Left where they are, not files this knows (yours?):")
        for path in left[:20]:
            print("  " + path)


def rename_group():
    if os.path.basename(GROUP) != "[vana]":
        return
    new = os.path.join(os.path.dirname(GROUP), "[dimmskii]")
    if os.path.exists(new):
        print("There's a [dimmskii] folder beside [vana] already: keep only one of them.")
        return
    os.chdir(os.path.dirname(GROUP))  # Windows doesn't rename a folder somebody is in
    try:
        os.rename(GROUP, new)
        print("Renamed the folder to [dimmskii]: cd into it again; GitHub Desktop asks where it went.")
    except OSError:
        print("Last, rename the [vana] folder to [dimmskii] yourself: something has it open (this window, GitHub\n"
              "Desktop, an editor). Until then it works as [vana] too.")


def main():
    if len(sys.argv) > 1:
        sys.exit(__doc__)
    if not os.path.isdir(os.path.join(GROUP, "dimmskii-core")):
        sys.exit("This copy isn't updated yet: git pull first.")
    server = server_folder()
    check_stopped(server)
    update_configs(server)
    move_databases()
    moved = move_old()
    if moved:
        print("Moved %d game files to dimmskii-retaildata" % moved)
    clean_up(server)
    rename_group()
    print("Done. Start the server; /status (it was /vanastatus) lists anything that isn't running.")


if __name__ == "__main__":
    main()
