// Copyright (c) 2026 Daniel Spears (coco-workshop, https://github.com/coco-workshop/coco3-gime87-tang)
// The die model's side of the program tests: rom font ram outdir frames keys(or -) keep. GPL-3.0-or-later.
#define CPU_ONLY
#include "COCO_CC"
int main(int argc, char **v) {
    b.rom = load(v[1]); auto font = load(v[2]); b.ram = load(v[3]); b.ram.resize(1 << 19); b.out = v[4]; int last = atoi(v[5]); b.keep = atoi(v[7]);
    std::vector<int> ks; if (v[6][0] != '-') { std::stringstream s(v[6]); std::string x; while (std::getline(s, x, ',')) ks.push_back(atoi(x.c_str())); }
    b.cart.assign(32768, 0xff); b.io = ioread; b.at_q = sample;
    for (int c = 0; c < 1024; c++) for (int k = 0; k < 5; k++) if (font[c] >> k & 1) b.m.p_font.data[(c * 5 + k) / 32] |= 1u << ((c * 5 + k) % 32);
    set(b.m.p_test__pin, 1); set(b.m.p_il, 7); set(b.m.p_a, 0xffff); set(b.m.p_rw, 1); set(b.m.p_rst, 1); for (int i = 0; i < 400; i++) b.step(); set(b.m.p_rst, 0);
    while (!b.m.p_e.data[0]) b.step(); while (b.m.p_e.data[0]) b.step();
    CC = I | F; DP = 0; idle(2); PC = rd16(0xfffe); idle(); b.state = 1; uint32_t was = 0; int fields = 0;
    while (b.seq < last) { insn(); uint32_t now = b.m.p_vs.data[0]; if (now && !was) fields++; was = now; bool k = false; for (int x : ks) if (fields >= x && fields < x + 4) k = true; key(k ? 'A' : 0); }
    std::ofstream(b.out + "/ram_die", std::ios::binary).write((char *)b.ram.data() + 0x70000, 0x8000);       // for regs.py
}
