# World on Edge art studies

## North Pass scale revision

![Compact buildings and an open yard in a broad snowy valley](boards/north-pass-scale.png)

Use this study for the relationship between the base and the valley. Give each structure a smaller pad and keep the yard open for growth. The distant farm and the road disappearing up the valley make the area feel inhabited beyond the match boundary. Keep infantry easy to pick against the snow.

The [measured layout](skirmish.md#room-to-build) defines how much land the buildings actually occupy. The painting illustrates the goal. It does not set collision sizes or camera calibration.

## North Pass close view

![Close view of the same snowy base with metalwork, warm bay lighting and tyre tracks](boards/north-pass-close.png)

The closer view sets a target for surface detail. Keep the same layout as the player scrolls. Let snow edges, vents and warm interiors come into focus while the vehicle lanes stay open. The two paintings illustrate the intended look. Use one continuous camera move in Godot to judge [detail transitions](presentation.md#detail-as-you-zoom) and [frame times](engineering.md#120-fps-at-full-hd).

## Earlier material and lighting studies

The buildings in these three images occupy too much land. Keep them as references for materials and colours only.

| [A · Port Kestrel](boards/port-kestrel.png) | [B · North Pass](boards/north-pass.png) | [C · Copper Basin](boards/copper-basin.png) |
| --- | --- | --- |
| ![Blue US base at the docks](boards/port-kestrel.png) | ![Red Russian base in snow](boards/north-pass.png) | ![Teal Chinese base in the desert](boards/copper-basin.png) |

These are generated concept paintings. They explore lighting, colour and silhouettes. The game camera, exact footprints and HUD still need testing in Godot. Country and terrain are independent choices, and players choose their own colours.

## A. Port Kestrel

![Wet dockside with a blue factory, crane and loaded miner](boards/port-kestrel.png)

The US factory uses a broad open bay and steel trusses. Keep the wet pavement and warm working lights. Reduce the ground clutter around infantry and soften the contrast on background cranes so that the construction yard stands out.

## B. North Pass

![Concrete service tower and red industrial buildings above a snowy road](boards/north-pass.png)

The Russian base uses precast concrete and a tall service tower. The dark tracks show where traffic is moving. Test the red markings in a second player colour and keep snow off the ownership stripes.

## C. Copper Basin

![Chinese factory and a modular refinery beside a copper field](boards/copper-basin.png)

The Chinese base uses modular bays with long skylights. The empty ground gives infantry room to read, and the remote refinery shows how the country's ability changes the map. Try the weathered materials from Port Kestrel at the revised scale.

For the [first in-engine review](presentation.md#first-art-review), compare the treatments on the same terrain with the same models and camera. Keep the camera fixed while comparing building sizes. Check placement with all five production tabs visible.
