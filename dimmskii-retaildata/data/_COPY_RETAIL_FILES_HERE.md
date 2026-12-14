# The files from your own GTA: San Andreas go in this folder

They're Rockstar's, so they aren't in the repository: git ignores everything in here but this file.

**Don't copy them by hand.** From the `[dimmskii]` folder, run (Python 3, PC v1.0 of the game):

    py tools\setup_gamefiles.py "C:\Program Files (x86)\Rockstar Games\GTA San Andreas"
    python3 tools/setup_gamefiles.py "/path/to/GTA San Andreas"

**Already had them in an older copy of the project?** Run it with no folder: it moves them here from
where they used to be.

    py tools\setup_gamefiles.py

Then restart the server. A missing file only costs what it holds, and the log says which. What each one
is for: `docs/setup.md`, step 3.

Setting up another machine: this whole folder can be copied over as it is.
