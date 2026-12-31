# Generates the icon layers: the six courses as six tiles, each in the color of the standalone app's
# icon, in two rows of glass.
# Usage: python3 Icon/make-layers.py  (writes to Icon/AppIcon.icon/Assets)
import json
from pathlib import Path

COLORS = ["#17907E", "#3567E0", "#4A8CF7", "#C4522A", "#007D9C", "#237A4B"]
SIZE, GAP = 236, 44
LEFT = (1024 - (3 * SIZE + 2 * GAP)) // 2
TOPS = [1024 // 2 - SIZE - GAP // 2, 1024 // 2 + GAP // 2]

here = Path(__file__).parent / "AppIcon.icon"
(here / "Assets").mkdir(parents=True, exist_ok=True)
for row, top in enumerate(TOPS):
    tiles = ""
    for col in range(3):
        x = LEFT + col * (SIZE + GAP)
        tiles += f'  <rect x="{x}" y="{top}" width="{SIZE}" height="{SIZE}" rx="58" fill="{COLORS[row * 3 + col]}"/>\n'
    (here / "Assets" / f"fileira{row + 1}.svg").write_text(
        '<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 1024 1024">\n' + tiles + "</svg>\n"
    )

group = lambda name: {
    "layers": [{"image-name": f"{name}.svg", "name": name, "glass": True}],
    "shadow": {"kind": "layer-color", "opacity": 0.5},
    "translucency": {"enabled": True, "value": 0.2},
}
icon = {
    "fill": {
        "linear-gradient": ["display-p3:0.16000,0.17000,0.20000,1.00000", "display-p3:0.05000,0.05500,0.07000,1.00000"],
        "orientation": {"start": {"x": 0.5, "y": 0}, "stop": {"x": 0.5, "y": 1}},
    },
    "groups": [group("fileira1"), group("fileira2")],
    "supported-platforms": {"squares": ["macOS"]},
}
(here / "icon.json").write_text(json.dumps(icon, indent=2) + "\n")
