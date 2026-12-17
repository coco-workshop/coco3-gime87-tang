// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (c) 2026 Daniel Spears (coco-workshop). GIME-TANG bring-up tests: hex digits on the HDMI test picture.
//
// bu_hex_pixel: is pixel (px, py) of a 5 x 7 hex digit lit? px 0..4 (left to right), py 0..6 (top to bottom).
// The tests draw each font pixel as an 8 x 8 block, so a digit is 40 x 56 pixels and a cell is 48 x 64.
module bu_hex_pixel(input [3:0] digit, input [2:0] px, input [2:0] py, output lit);
    reg [4:0] row;
    always @* begin
        case ({digit, py})
            // 0
            7'h00: row = 5'b01110; 7'h01: row = 5'b10001; 7'h02: row = 5'b10011; 7'h03: row = 5'b10101;
            7'h04: row = 5'b11001; 7'h05: row = 5'b10001; 7'h06: row = 5'b01110;
            // 1
            7'h08: row = 5'b00100; 7'h09: row = 5'b01100; 7'h0A: row = 5'b00100; 7'h0B: row = 5'b00100;
            7'h0C: row = 5'b00100; 7'h0D: row = 5'b00100; 7'h0E: row = 5'b01110;
            // 2
            7'h10: row = 5'b01110; 7'h11: row = 5'b10001; 7'h12: row = 5'b00001; 7'h13: row = 5'b00010;
            7'h14: row = 5'b00100; 7'h15: row = 5'b01000; 7'h16: row = 5'b11111;
            // 3
            7'h18: row = 5'b11111; 7'h19: row = 5'b00010; 7'h1A: row = 5'b00100; 7'h1B: row = 5'b00010;
            7'h1C: row = 5'b00001; 7'h1D: row = 5'b10001; 7'h1E: row = 5'b01110;
            // 4
            7'h20: row = 5'b00010; 7'h21: row = 5'b00110; 7'h22: row = 5'b01010; 7'h23: row = 5'b10010;
            7'h24: row = 5'b11111; 7'h25: row = 5'b00010; 7'h26: row = 5'b00010;
            // 5
            7'h28: row = 5'b11111; 7'h29: row = 5'b10000; 7'h2A: row = 5'b11110; 7'h2B: row = 5'b00001;
            7'h2C: row = 5'b00001; 7'h2D: row = 5'b10001; 7'h2E: row = 5'b01110;
            // 6
            7'h30: row = 5'b00110; 7'h31: row = 5'b01000; 7'h32: row = 5'b10000; 7'h33: row = 5'b11110;
            7'h34: row = 5'b10001; 7'h35: row = 5'b10001; 7'h36: row = 5'b01110;
            // 7
            7'h38: row = 5'b11111; 7'h39: row = 5'b00001; 7'h3A: row = 5'b00010; 7'h3B: row = 5'b00100;
            7'h3C: row = 5'b01000; 7'h3D: row = 5'b01000; 7'h3E: row = 5'b01000;
            // 8
            7'h40: row = 5'b01110; 7'h41: row = 5'b10001; 7'h42: row = 5'b10001; 7'h43: row = 5'b01110;
            7'h44: row = 5'b10001; 7'h45: row = 5'b10001; 7'h46: row = 5'b01110;
            // 9
            7'h48: row = 5'b01110; 7'h49: row = 5'b10001; 7'h4A: row = 5'b10001; 7'h4B: row = 5'b01111;
            7'h4C: row = 5'b00001; 7'h4D: row = 5'b00010; 7'h4E: row = 5'b01100;
            // A
            7'h50: row = 5'b01110; 7'h51: row = 5'b10001; 7'h52: row = 5'b10001; 7'h53: row = 5'b11111;
            7'h54: row = 5'b10001; 7'h55: row = 5'b10001; 7'h56: row = 5'b10001;
            // B
            7'h58: row = 5'b11110; 7'h59: row = 5'b10001; 7'h5A: row = 5'b10001; 7'h5B: row = 5'b11110;
            7'h5C: row = 5'b10001; 7'h5D: row = 5'b10001; 7'h5E: row = 5'b11110;
            // C
            7'h60: row = 5'b01110; 7'h61: row = 5'b10001; 7'h62: row = 5'b10000; 7'h63: row = 5'b10000;
            7'h64: row = 5'b10000; 7'h65: row = 5'b10001; 7'h66: row = 5'b01110;
            // D
            7'h68: row = 5'b11110; 7'h69: row = 5'b10001; 7'h6A: row = 5'b10001; 7'h6B: row = 5'b10001;
            7'h6C: row = 5'b10001; 7'h6D: row = 5'b10001; 7'h6E: row = 5'b11110;
            // E
            7'h70: row = 5'b11111; 7'h71: row = 5'b10000; 7'h72: row = 5'b10000; 7'h73: row = 5'b11110;
            7'h74: row = 5'b10000; 7'h75: row = 5'b10000; 7'h76: row = 5'b11111;
            // F
            7'h78: row = 5'b11111; 7'h79: row = 5'b10000; 7'h7A: row = 5'b10000; 7'h7B: row = 5'b11110;
            7'h7C: row = 5'b10000; 7'h7D: row = 5'b10000; 7'h7E: row = 5'b10000;
            default: row = 5'b00000;
        endcase
    end
    assign lit = (px < 5) ? row[4 - px] : 1'b0;
endmodule
