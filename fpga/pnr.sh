#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
# Open-source place and route, step 2: pnr.sh <yosys json>. Run from a folder under /home (yowasp cannot see /tmp).
yowasp-nextpnr-himbaechel-gowin --json ${1:-t.json} --write p.json --device GW2AR-LV18QN88C8/I7 --vopt family=GW2A-18C --vopt cst=${CST:-gime_tang_open.cst} --vopt sspi_as_gpio --freq 114.6 --timing-allow-fail --report rep.json
