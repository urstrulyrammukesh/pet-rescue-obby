#!/usr/bin/env python3
"""Build PetRescueObby.rbxlx, a Roblox place file you can open directly in Roblox Studio.

The place contains:
  Workspace > SpawnLocation            (the start pad; the course itself is built by the script)
  ServerScriptService > PetRescueServer (src/server/PetRescueServer.server.luau)
  StarterPlayer > StarterPlayerScripts > PetRescueClient (src/client/PetRescueClient.client.luau)

Usage: python3 build.py
"""
import os
from xml.sax.saxutils import escape

ROOT = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(ROOT, "PetRescueObby.rbxlx")
_ref = 0


def ref():
    global _ref
    _ref += 1
    return f"RBX{_ref:08X}"


def read(rel):
    with open(os.path.join(ROOT, rel), encoding="utf-8") as f:
        src = f.read()
    assert "]]>" not in src, f"{rel} contains ]]>, which would break the CDATA block"
    return src


def item(cls, props, children=""):
    return f'<Item class="{cls}" referent="{ref()}"><Properties>{props}</Properties>{children}</Item>\n'


def name(n):
    return f'<string name="Name">{escape(n)}</string>'


def script(cls, n, source):
    return item(cls, name(n) + f'<bool name="Disabled">false</bool><ProtectedString name="Source"><![CDATA[{source}]]></ProtectedString>')


def cframe(x, y, z):
    return (f'<CoordinateFrame name="CFrame"><X>{x}</X><Y>{y}</Y><Z>{z}</Z>'
            '<R00>1</R00><R01>0</R01><R02>0</R02><R10>0</R10><R11>1</R11><R12>0</R12>'
            '<R20>0</R20><R21>0</R21><R22>1</R22></CoordinateFrame>')


def color(r, g, b):
    return f'<Color3uint8 name="Color3uint8">{(0xFF << 24) | (r << 16) | (g << 8) | b}</Color3uint8>'


spawn = item("SpawnLocation",
             name("SpawnLocation")
             + '<bool name="Anchored">true</bool><bool name="Neutral">true</bool><int name="Duration">0</int>'
             + '<bool name="AllowTeamChangeOnTouch">false</bool>'
             + cframe(0, 30.5, 0)
             + '<Vector3 name="size"><X>12</X><Y>1</Y><Z>12</Z></Vector3>'
             + color(255, 140, 200)
             + '<token name="TopSurface">0</token><token name="BottomSurface">0</token>')

workspace = item("Workspace", name("Workspace"), spawn)
lighting = item("Lighting", name("Lighting") + '<float name="ClockTime">14</float><float name="Brightness">2.5</float>')
server = item("ServerScriptService", name("ServerScriptService"),
              script("Script", "PetRescueServer", read("src/server/PetRescueServer.server.luau")))
player_scripts = item("StarterPlayerScripts", name("StarterPlayerScripts"),
                      script("LocalScript", "PetRescueClient", read("src/client/PetRescueClient.client.luau")))
starter_player = item("StarterPlayer", name("StarterPlayer"), player_scripts)

xml = ('<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" '
       'xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" '
       'xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4">\n'
       + workspace + lighting + server + starter_player + '</roblox>\n')

with open(OUT, "w", encoding="utf-8") as f:
    f.write(xml)
print("wrote", os.path.relpath(OUT, ROOT))
