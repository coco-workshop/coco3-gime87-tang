# Video modes

Every video mode and the registers that select it. Two columns say where a mode works:

- **On a GIME87?** Yes: a CoCo 3's own mode, the same on a GIME87 and here. **No:** not on a GIME87, which shows something else with the same settings.
- **Needs on GIME-TANG:** nothing, or the bit of $FF8A that has to be on first: bit 0 for the enhanced modes (write $47, $54, $01 to $FF8A), bit 3 for semigraphics 6 ([REGISTERS.md](REGISTERS.md)).
  Off at power-up and after reset, and then GIME-TANG shows what a GIME87 shows.

**Checked:** in simulation, the CoCo 3 text and graphics modes and the CoCo 1/2 modes give the same picture as the 1987 GIME87 model of gime-die (`fpga/sim/beam/stills.py`); the
enhanced ones match our own specification (`enhanced.py`), no GIME-X was compared. The BASIC column's values are those in the CoCo 3's ROM. Not yet run in a CoCo.

## Modes

Hex columns are the whole byte to write, with 60 Hz and nothing else switched on.

### Heights

For the CoCo 3 modes. The next table gives the $FF99 value for 192, 200 and 225 lines; the others are added to its 192-line value.

| Lines | On a GIME87? | Needs on GIME-TANG | $FF99 | Works with | Text rows of 8 lines |
|---|---|---|---|---|---|
| 192 | Yes | nothing | from the table | every mode | 24 |
| 199 ("200") | Yes | nothing | + $20 | every mode | 24 |
| 225 | Yes | nothing | + $60 | every mode | 28 |
| 210 | **No** | $FF8A bit 0 | + $40 | every mode but those with full border | 26 |
| 240 | **No** | $FF8A bit 0 | + $40 | the modes with full border only | 30 |
| 384, 398, 420, 450 | **No** | $FF8A bit 0 | 192, 199, 210, 225 lines + $80 | graphics with rows of up to 320 bytes except 160 bytes in 2 colors (1280 pixels); all text | 48, 49, 52, 56 |
| 480 | **No** | $FF8A bit 0 | + $C0 | full border: text, and graphics with rows of 88 and 176 bytes | 60 |

384 lines and more show on HDMI only. Examples: 80 x 50 text is $FF98 = $04 (9 lines a row), $FF99 = $F5; 80 x 56 is $03, $F5; 88 x 60 is $43, $D1; 704 x 480 in 4 colors is $C0, $D1.

### All modes

<table>
<thead>
<tr><th rowspan="3">Mode</th><th rowspan="3">On a GIME87?</th><th rowspan="3">Needs on GIME-TANG</th><th rowspan="3">Colors</th><th>INIT0</th><th colspan="4">VMODE</th><th colspan="5">VRES</th><th>VSC</th><th colspan="3">PIA1 port B</th><th>SAM</th><th rowspan="3">Bytes per row</th><th rowspan="3">Bytes, 192 lines</th><th rowspan="3">BASIC</th></tr>
<tr><th>$FF90</th><th colspan="4">$FF98</th><th colspan="5">$FF99</th><th>$FF9C</th><th colspan="3">$FF22</th><th>$FFC0-5</th></tr>
<tr><th>Hex</th><th>BP</th><th>WIDE</th><th>LPR</th><th>Hex</th><th>HRES</th><th>CRES</th><th>Hex, 192 lines</th><th>200 lines</th><th>225 lines</th><th>Hex</th><th>A/G</th><th>GM2-0</th><th>Hex</th><th>V2-V0</th></tr>
</thead>
<tbody>
<tr><th colspan="22" align="left">CoCo 3 text</th></tr>
<tr><td>88 columns, full border</td><td><b>No</b></td><td>$FF8A bit 0</td><td>8 + 8</td><td>4C</td><td>0</td><td>1</td><td>011</td><td>43</td><td>100</td><td>01</td><td>11</td><td>31</td><td>71</td><td>00</td><td>–</td><td>–</td><td>–</td><td>–</td><td>176</td><td>4,224</td><td></td></tr>
<tr><td>88 columns, full border</td><td><b>No</b></td><td>$FF8A bit 0</td><td>2</td><td>4C</td><td>0</td><td>1</td><td>011</td><td>43</td><td>100</td><td>00</td><td>10</td><td>30</td><td>70</td><td>00</td><td>–</td><td>–</td><td>–</td><td>–</td><td>88</td><td>2,112</td><td></td></tr>
<tr><td>80 columns</td><td>Yes</td><td>nothing</td><td>8 + 8</td><td>4C</td><td>0</td><td>0</td><td>011</td><td>03</td><td>101</td><td>01</td><td>15</td><td>35</td><td>75</td><td>00</td><td>–</td><td>–</td><td>–</td><td>–</td><td>160</td><td>3,840</td><td>WIDTH 80</td></tr>
<tr><td>80 columns</td><td>Yes</td><td>nothing</td><td>2</td><td>4C</td><td>0</td><td>0</td><td>011</td><td>03</td><td>101</td><td>00</td><td>14</td><td>34</td><td>74</td><td>00</td><td>–</td><td>–</td><td>–</td><td>–</td><td>80</td><td>1,920</td><td></td></tr>
<tr><td>64 columns</td><td>Yes</td><td>nothing</td><td>8 + 8</td><td>4C</td><td>0</td><td>0</td><td>011</td><td>03</td><td>100</td><td>01</td><td>11</td><td>31</td><td>71</td><td>00</td><td>–</td><td>–</td><td>–</td><td>–</td><td>128</td><td>3,072</td><td></td></tr>
<tr><td>64 columns</td><td>Yes</td><td>nothing</td><td>2</td><td>4C</td><td>0</td><td>0</td><td>011</td><td>03</td><td>100</td><td>00</td><td>10</td><td>30</td><td>70</td><td>00</td><td>–</td><td>–</td><td>–</td><td>–</td><td>64</td><td>1,536</td><td></td></tr>
<tr><td>44 columns, full border</td><td><b>No</b></td><td>$FF8A bit 0</td><td>8 + 8</td><td>4C</td><td>0</td><td>1</td><td>011</td><td>43</td><td>000</td><td>01</td><td>01</td><td>21</td><td>61</td><td>00</td><td>–</td><td>–</td><td>–</td><td>–</td><td>88</td><td>2,112</td><td></td></tr>
<tr><td>44 columns, full border</td><td><b>No</b></td><td>$FF8A bit 0</td><td>2</td><td>4C</td><td>0</td><td>1</td><td>011</td><td>43</td><td>000</td><td>00</td><td>00</td><td>20</td><td>60</td><td>00</td><td>–</td><td>–</td><td>–</td><td>–</td><td>48</td><td>1,152</td><td></td></tr>
<tr><td>40 columns</td><td>Yes</td><td>nothing</td><td>8 + 8</td><td>4C</td><td>0</td><td>0</td><td>011</td><td>03</td><td>001</td><td>01</td><td>05</td><td>25</td><td>65</td><td>00</td><td>–</td><td>–</td><td>–</td><td>–</td><td>80</td><td>1,920</td><td>WIDTH 40</td></tr>
<tr><td>40 columns</td><td>Yes</td><td>nothing</td><td>2</td><td>4C</td><td>0</td><td>0</td><td>011</td><td>03</td><td>001</td><td>00</td><td>04</td><td>24</td><td>64</td><td>00</td><td>–</td><td>–</td><td>–</td><td>–</td><td>40</td><td>960</td><td></td></tr>
<tr><td>32 columns</td><td>Yes</td><td>nothing</td><td>8 + 8</td><td>4C</td><td>0</td><td>0</td><td>011</td><td>03</td><td>000</td><td>01</td><td>01</td><td>21</td><td>61</td><td>00</td><td>–</td><td>–</td><td>–</td><td>–</td><td>64</td><td>1,536</td><td></td></tr>
<tr><td>32 columns</td><td>Yes</td><td>nothing</td><td>2</td><td>4C</td><td>0</td><td>0</td><td>011</td><td>03</td><td>000</td><td>00</td><td>00</td><td>20</td><td>60</td><td>00</td><td>–</td><td>–</td><td>–</td><td>–</td><td>32</td><td>768</td><td></td></tr>
<tr><th colspan="22" align="left">CoCo 3 graphics</th></tr>
<tr><td>704 pixels, full border</td><td><b>No</b></td><td>$FF8A bit 0</td><td>256</td><td>4C</td><td>1</td><td>1</td><td>000</td><td>C0</td><td>111</td><td>11</td><td>1F</td><td>3F</td><td>7F</td><td>00</td><td>–</td><td>–</td><td>–</td><td>–</td><td>704</td><td>135,168</td><td></td></tr>
<tr><td>704 pixels, full border</td><td><b>No</b></td><td>$FF8A bit 0</td><td>16</td><td>4C</td><td>1</td><td>1</td><td>000</td><td>C0</td><td>101</td><td>10</td><td>16</td><td>36</td><td>76</td><td>00</td><td>–</td><td>–</td><td>–</td><td>–</td><td>352</td><td>67,584</td><td></td></tr>
<tr><td>704 pixels, full border</td><td><b>No</b></td><td>$FF8A bit 0</td><td>4</td><td>4C</td><td>1</td><td>1</td><td>000</td><td>C0</td><td>100</td><td>01</td><td>11</td><td>31</td><td>71</td><td>00</td><td>–</td><td>–</td><td>–</td><td>–</td><td>176</td><td>33,792</td><td></td></tr>
<tr><td>704 pixels, full border</td><td><b>No</b></td><td>$FF8A bit 0</td><td>2</td><td>4C</td><td>1</td><td>1</td><td>000</td><td>C0</td><td>110</td><td>00</td><td>18</td><td>38</td><td>78</td><td>00</td><td>–</td><td>–</td><td>–</td><td>–</td><td>88</td><td>16,896</td><td></td></tr>
<tr><td>640 pixels</td><td><b>No</b></td><td>$FF8A bit 0</td><td>256</td><td>4C</td><td>1</td><td>1</td><td>000</td><td>C0</td><td>011</td><td>11</td><td>0F</td><td>2F</td><td>6F</td><td>00</td><td>–</td><td>–</td><td>–</td><td>–</td><td>640</td><td>122,880</td><td></td></tr>
<tr><td>640 pixels</td><td><b>No</b></td><td>$FF8A bit 0</td><td>16</td><td>4C</td><td>1</td><td>1</td><td>000</td><td>C0</td><td>001</td><td>10</td><td>06</td><td>26</td><td>66</td><td>00</td><td>–</td><td>–</td><td>–</td><td>–</td><td>320</td><td>61,440</td><td></td></tr>
<tr><td>640 pixels</td><td>Yes</td><td>nothing</td><td>4</td><td>4C</td><td>1</td><td>0</td><td>000</td><td>80</td><td>111</td><td>01</td><td>1D</td><td>3D</td><td>7D</td><td>00</td><td>–</td><td>–</td><td>–</td><td>–</td><td>160</td><td>30,720</td><td>HSCREEN 4</td></tr>
<tr><td>640 pixels</td><td>Yes</td><td>nothing</td><td>2</td><td>4C</td><td>1</td><td>0</td><td>000</td><td>80</td><td>101</td><td>00</td><td>14</td><td>34</td><td>74</td><td>00</td><td>–</td><td>–</td><td>–</td><td>–</td><td>80</td><td>15,360</td><td>HSCREEN 3</td></tr>
<tr><td>512 pixels</td><td><b>No</b></td><td>$FF8A bit 0</td><td>256</td><td>4C</td><td>1</td><td>1</td><td>000</td><td>C0</td><td>010</td><td>11</td><td>0B</td><td>2B</td><td>6B</td><td>00</td><td>–</td><td>–</td><td>–</td><td>–</td><td>512</td><td>98,304</td><td></td></tr>
<tr><td>512 pixels</td><td><b>No</b></td><td>$FF8A bit 0</td><td>16</td><td>4C</td><td>1</td><td>1</td><td>000</td><td>C0</td><td>000</td><td>10</td><td>02</td><td>22</td><td>62</td><td>00</td><td>–</td><td>–</td><td>–</td><td>–</td><td>256</td><td>49,152</td><td></td></tr>
<tr><td>512 pixels</td><td>Yes</td><td>nothing</td><td>4</td><td>4C</td><td>1</td><td>0</td><td>000</td><td>80</td><td>110</td><td>01</td><td>19</td><td>39</td><td>79</td><td>00</td><td>–</td><td>–</td><td>–</td><td>–</td><td>128</td><td>24,576</td><td></td></tr>
<tr><td>512 pixels</td><td>Yes</td><td>nothing</td><td>2</td><td>4C</td><td>1</td><td>0</td><td>000</td><td>80</td><td>100</td><td>00</td><td>10</td><td>30</td><td>70</td><td>00</td><td>–</td><td>–</td><td>–</td><td>–</td><td>64</td><td>12,288</td><td></td></tr>
<tr><td>352 pixels, full border</td><td><b>No</b></td><td>$FF8A bit 0</td><td>256</td><td>4C</td><td>1</td><td>1</td><td>000</td><td>C0</td><td>101</td><td>11</td><td>17</td><td>37</td><td>77</td><td>00</td><td>–</td><td>–</td><td>–</td><td>–</td><td>352</td><td>67,584</td><td></td></tr>
<tr><td>352 pixels, full border</td><td><b>No</b></td><td>$FF8A bit 0</td><td>16</td><td>4C</td><td>1</td><td>1</td><td>000</td><td>C0</td><td>100</td><td>10</td><td>12</td><td>32</td><td>72</td><td>00</td><td>–</td><td>–</td><td>–</td><td>–</td><td>176</td><td>33,792</td><td></td></tr>
<tr><td>352 pixels, full border</td><td><b>No</b></td><td>$FF8A bit 0</td><td>4</td><td>4C</td><td>1</td><td>1</td><td>000</td><td>C0</td><td>110</td><td>01</td><td>19</td><td>39</td><td>79</td><td>00</td><td>–</td><td>–</td><td>–</td><td>–</td><td>88</td><td>16,896</td><td></td></tr>
<tr><td>320 pixels</td><td><b>No</b></td><td>$FF8A bit 0</td><td>256</td><td>4C</td><td>1</td><td>1</td><td>000</td><td>C0</td><td>001</td><td>11</td><td>07</td><td>27</td><td>67</td><td>00</td><td>–</td><td>–</td><td>–</td><td>–</td><td>320</td><td>61,440</td><td></td></tr>
<tr><td>320 pixels</td><td>Yes</td><td>nothing</td><td>16</td><td>4C</td><td>1</td><td>0</td><td>000</td><td>80</td><td>111</td><td>10</td><td>1E</td><td>3E</td><td>7E</td><td>00</td><td>–</td><td>–</td><td>–</td><td>–</td><td>160</td><td>30,720</td><td>HSCREEN 2</td></tr>
<tr><td>320 pixels</td><td>Yes</td><td>nothing</td><td>4</td><td>4C</td><td>1</td><td>0</td><td>000</td><td>80</td><td>101</td><td>01</td><td>15</td><td>35</td><td>75</td><td>00</td><td>–</td><td>–</td><td>–</td><td>–</td><td>80</td><td>15,360</td><td>HSCREEN 1</td></tr>
<tr><td>320 pixels</td><td>Yes</td><td>nothing</td><td>2</td><td>4C</td><td>1</td><td>0</td><td>000</td><td>80</td><td>011</td><td>00</td><td>0C</td><td>2C</td><td>6C</td><td>00</td><td>–</td><td>–</td><td>–</td><td>–</td><td>40</td><td>7,680</td><td></td></tr>
<tr><td>256 pixels</td><td><b>No</b></td><td>$FF8A bit 0</td><td>256</td><td>4C</td><td>1</td><td>1</td><td>000</td><td>C0</td><td>000</td><td>11</td><td>03</td><td>23</td><td>63</td><td>00</td><td>–</td><td>–</td><td>–</td><td>–</td><td>256</td><td>49,152</td><td></td></tr>
<tr><td>256 pixels</td><td>Yes</td><td>nothing</td><td>16</td><td>4C</td><td>1</td><td>0</td><td>000</td><td>80</td><td>110</td><td>10</td><td>1A</td><td>3A</td><td>7A</td><td>00</td><td>–</td><td>–</td><td>–</td><td>–</td><td>128</td><td>24,576</td><td></td></tr>
<tr><td>256 pixels</td><td>Yes</td><td>nothing</td><td>4</td><td>4C</td><td>1</td><td>0</td><td>000</td><td>80</td><td>100</td><td>01</td><td>11</td><td>31</td><td>71</td><td>00</td><td>–</td><td>–</td><td>–</td><td>–</td><td>64</td><td>12,288</td><td></td></tr>
<tr><td>256 pixels</td><td>Yes</td><td>nothing</td><td>2</td><td>4C</td><td>1</td><td>0</td><td>000</td><td>80</td><td>010</td><td>00</td><td>08</td><td>28</td><td>68</td><td>00</td><td>–</td><td>–</td><td>–</td><td>–</td><td>32</td><td>6,144</td><td></td></tr>
<tr><td>176 pixels, full border</td><td><b>No</b></td><td>$FF8A bit 0</td><td>256</td><td>4C</td><td>1</td><td>1</td><td>000</td><td>C0</td><td>100</td><td>11</td><td>13</td><td>33</td><td>73</td><td>00</td><td>–</td><td>–</td><td>–</td><td>–</td><td>176</td><td>33,792</td><td></td></tr>
<tr><td>160 pixels</td><td><b>No</b></td><td>$FF8A bit 0</td><td>256</td><td>4C</td><td>1</td><td>0</td><td>000</td><td>80</td><td>111</td><td>11</td><td>1F</td><td>3F</td><td>7F</td><td>00</td><td>–</td><td>–</td><td>–</td><td>–</td><td>160</td><td>30,720</td><td></td></tr>
<tr><td>160 pixels</td><td>Yes</td><td>nothing</td><td>16</td><td>4C</td><td>1</td><td>0</td><td>000</td><td>80</td><td>101</td><td>10</td><td>16</td><td>36</td><td>76</td><td>00</td><td>–</td><td>–</td><td>–</td><td>–</td><td>80</td><td>15,360</td><td></td></tr>
<tr><td>160 pixels</td><td>Yes</td><td>nothing</td><td>4</td><td>4C</td><td>1</td><td>0</td><td>000</td><td>80</td><td>011</td><td>01</td><td>0D</td><td>2D</td><td>6D</td><td>00</td><td>–</td><td>–</td><td>–</td><td>–</td><td>40</td><td>7,680</td><td></td></tr>
<tr><td>128 pixels</td><td><b>No</b></td><td>$FF8A bit 0</td><td>256</td><td>4C</td><td>1</td><td>0</td><td>000</td><td>80</td><td>110</td><td>11</td><td>1B</td><td>3B</td><td>7B</td><td>00</td><td>–</td><td>–</td><td>–</td><td>–</td><td>128</td><td>24,576</td><td></td></tr>
<tr><td>128 pixels</td><td>Yes</td><td>nothing</td><td>16</td><td>4C</td><td>1</td><td>0</td><td>000</td><td>80</td><td>100</td><td>10</td><td>12</td><td>32</td><td>72</td><td>00</td><td>–</td><td>–</td><td>–</td><td>–</td><td>64</td><td>12,288</td><td></td></tr>
<tr><td>128 pixels</td><td>Yes</td><td>nothing</td><td>4</td><td>4C</td><td>1</td><td>0</td><td>000</td><td>80</td><td>010</td><td>01</td><td>09</td><td>29</td><td>69</td><td>00</td><td>–</td><td>–</td><td>–</td><td>–</td><td>32</td><td>6,144</td><td></td></tr>
<tr><td>128 pixels</td><td>Yes</td><td>nothing</td><td>2</td><td>4C</td><td>1</td><td>0</td><td>000</td><td>80</td><td>000</td><td>00</td><td>00</td><td>20</td><td>60</td><td>00</td><td>–</td><td>–</td><td>–</td><td>–</td><td>16</td><td>3,072</td><td></td></tr>
<tr><td>80 pixels</td><td><b>No</b></td><td>$FF8A bit 0</td><td>256</td><td>4C</td><td>1</td><td>0</td><td>000</td><td>80</td><td>101</td><td>11</td><td>17</td><td>37</td><td>77</td><td>00</td><td>–</td><td>–</td><td>–</td><td>–</td><td>80</td><td>15,360</td><td></td></tr>
<tr><td>80 pixels</td><td>Yes</td><td>nothing</td><td>16</td><td>4C</td><td>1</td><td>0</td><td>000</td><td>80</td><td>011</td><td>10</td><td>0E</td><td>2E</td><td>6E</td><td>00</td><td>–</td><td>–</td><td>–</td><td>–</td><td>40</td><td>7,680</td><td></td></tr>
<tr><td>64 pixels</td><td><b>No</b></td><td>$FF8A bit 0</td><td>256</td><td>4C</td><td>1</td><td>0</td><td>000</td><td>80</td><td>100</td><td>11</td><td>13</td><td>33</td><td>73</td><td>00</td><td>–</td><td>–</td><td>–</td><td>–</td><td>64</td><td>12,288</td><td></td></tr>
<tr><td>64 pixels</td><td>Yes</td><td>nothing</td><td>16</td><td>4C</td><td>1</td><td>0</td><td>000</td><td>80</td><td>010</td><td>10</td><td>0A</td><td>2A</td><td>6A</td><td>00</td><td>–</td><td>–</td><td>–</td><td>–</td><td>32</td><td>6,144</td><td></td></tr>
<tr><td>64 pixels</td><td>Yes</td><td>nothing</td><td>4</td><td>4C</td><td>1</td><td>0</td><td>000</td><td>80</td><td>000</td><td>01</td><td>01</td><td>21</td><td>61</td><td>00</td><td>–</td><td>–</td><td>–</td><td>–</td><td>16</td><td>3,072</td><td></td></tr>
<tr><th colspan="22" align="left">CoCo 1/2 modes</th></tr>
<tr><td>32 x 16 text</td><td>Yes</td><td>nothing</td><td>text</td><td>CC</td><td>0</td><td>0</td><td>000</td><td>00</td><td>000</td><td>00</td><td>00</td><td>–</td><td>–</td><td>0F</td><td>0</td><td>000</td><td>00</td><td>000</td><td>32</td><td>512</td><td>WIDTH 32</td></tr>
<tr><td>64 x 48 semigraphics 6</td><td><b>No</b></td><td>$FF8A bit 3</td><td>4 + black, text</td><td>CC</td><td>0</td><td>0</td><td>000</td><td>00</td><td>000</td><td>00</td><td>00</td><td>–</td><td>–</td><td>0F</td><td>0</td><td>001</td><td>10</td><td>000</td><td>32</td><td>512</td><td></td></tr>
<tr><td>64 x 64 semigraphics 8</td><td><b>No</b></td><td>$FF8A bit 0</td><td>8 + black, text</td><td>CC</td><td>0</td><td>0</td><td>000</td><td>00</td><td>000</td><td>00</td><td>00</td><td>–</td><td>–</td><td>0F</td><td>0</td><td>000</td><td>00</td><td>010</td><td>32</td><td>2,048</td><td></td></tr>
<tr><td>64 x 96 semigraphics 12</td><td><b>No</b></td><td>$FF8A bit 0</td><td>8 + black, text</td><td>CC</td><td>0</td><td>0</td><td>000</td><td>00</td><td>000</td><td>00</td><td>00</td><td>–</td><td>–</td><td>0F</td><td>0</td><td>000</td><td>00</td><td>100</td><td>32</td><td>3,072</td><td></td></tr>
<tr><td>64 x 192 semigraphics 24</td><td><b>No</b></td><td>$FF8A bit 0</td><td>8 + black, text</td><td>CC</td><td>0</td><td>0</td><td>000</td><td>00</td><td>000</td><td>00</td><td>00</td><td>–</td><td>–</td><td>0F</td><td>0</td><td>000</td><td>00</td><td>110</td><td>32</td><td>6,144</td><td></td></tr>
<tr><td>64 x 64</td><td>Yes</td><td>nothing</td><td>4</td><td>CC</td><td>0</td><td>0</td><td>000</td><td>00</td><td>000</td><td>00</td><td>00</td><td>–</td><td>–</td><td>0F</td><td>1</td><td>000</td><td>80</td><td>001</td><td>16</td><td>1,024</td><td></td></tr>
<tr><td>128 x 64</td><td>Yes</td><td>nothing</td><td>2</td><td>CC</td><td>0</td><td>0</td><td>000</td><td>00</td><td>000</td><td>00</td><td>00</td><td>–</td><td>–</td><td>0F</td><td>1</td><td>001</td><td>90</td><td>001</td><td>16</td><td>1,024</td><td></td></tr>
<tr><td>128 x 64</td><td>Yes</td><td>nothing</td><td>4</td><td>CC</td><td>0</td><td>0</td><td>000</td><td>00</td><td>000</td><td>00</td><td>00</td><td>–</td><td>–</td><td>0F</td><td>1</td><td>010</td><td>A0</td><td>010</td><td>32</td><td>2,048</td><td></td></tr>
<tr><td>128 x 96</td><td>Yes</td><td>nothing</td><td>2</td><td>CC</td><td>0</td><td>0</td><td>000</td><td>00</td><td>000</td><td>00</td><td>00</td><td>–</td><td>–</td><td>0F</td><td>1</td><td>011</td><td>B0</td><td>011</td><td>16</td><td>1,536</td><td>PMODE 0</td></tr>
<tr><td>128 x 96</td><td>Yes</td><td>nothing</td><td>4</td><td>CC</td><td>0</td><td>0</td><td>000</td><td>00</td><td>000</td><td>00</td><td>00</td><td>–</td><td>–</td><td>0F</td><td>1</td><td>100</td><td>C0</td><td>100</td><td>32</td><td>3,072</td><td>PMODE 1</td></tr>
<tr><td>128 x 192</td><td>Yes</td><td>nothing</td><td>2</td><td>CC</td><td>0</td><td>0</td><td>000</td><td>00</td><td>000</td><td>00</td><td>00</td><td>–</td><td>–</td><td>0F</td><td>1</td><td>101</td><td>D0</td><td>101</td><td>16</td><td>3,072</td><td>PMODE 2</td></tr>
<tr><td>128 x 192</td><td>Yes</td><td>nothing</td><td>4</td><td>CC</td><td>0</td><td>0</td><td>000</td><td>00</td><td>000</td><td>00</td><td>00</td><td>–</td><td>–</td><td>0F</td><td>1</td><td>110</td><td>E0</td><td>110</td><td>32</td><td>6,144</td><td>PMODE 3</td></tr>
<tr><td>256 x 192</td><td>Yes</td><td>nothing</td><td>2</td><td>CC</td><td>0</td><td>0</td><td>000</td><td>00</td><td>000</td><td>00</td><td>00</td><td>–</td><td>–</td><td>0F</td><td>1</td><td>111</td><td>F0</td><td>110</td><td>32</td><td>6,144</td><td>PMODE 4</td></tr>
</tbody>
</table>

- **Enhanced modes:** first write $47, $54, $01 to $FF8A ($03 to keep them through the reset button) ([REGISTERS.md](REGISTERS.md)). A palette
  entry: the color in $FFB0, then the entry's number in $FFE0.
- **Enhanced text font:** bit 2 of $FF8A gives all CoCo 3 text modes 256 characters, line graphics among them; the character byte's bit 7 then counts ([ENHANCED-MODES.md](ENHANCED-MODES.md), section 8).
- **450 lines:** set $FF99 bit 7 (add $80 to the $FF99 value in the table) in a CoCo 3 mode. Every line of the screen then shows a row of its own where it showed the same twice: 384, 398, 420 or
  450 lines for LPF 00, 01, 10 and 11, half as high, and the lines per row in $FF98 count these. The screen takes twice the bytes. It works with every row of up to 320 bytes but 160 bytes in 2 colors: 640 dots
  in 16 colors, 320 in 256. In CoCo 3 text it gives twice the rows of letters half as high: $FF98 = 04 and $FF99 = F5 is 80 x 50, $FF98 = 03 is 80 x 56. In the CoCo 1/2 modes, with rows of 512 and 640 bytes, and while locked, the bit does nothing.
- **210 lines (enhanced):** in the CoCo 3 modes, text too, set $FF99 bits 6-5 to 10: the 192-line value in the table plus $40. The picture starts 8 lines above and ends 10 below that
  of 192 lines. Locked, and in the CoCo 1/2 modes, it is as on a GIME87: no line starts or ends the picture.
- **Full border (enhanced):** 176, 352 or 704 dots across the border area. For all 240 lines set $FF99 bits 6-5 to 10: the 192-line value in the table plus $40. With rows of 88 and 176 bytes, bit 7 (plus $80) makes that 480 lines
  and twice the bytes ([ENHANCED-MODES.md](ENHANCED-MODES.md), section 10).
- **Full border, text (enhanced):** 88 and 44 columns: the $FF99 values of 64 and 32 columns with $FF98 = $43. $51 gives 88 x 30, $D1 88 x 60, $41 44 x 30, all with attributes (same section).
- **Semigraphics 6:** set bit 3 of $FF8A first (write $47, $54, $08; bit 0 is not needed). A byte from $80 up is then two blocks across and three down in one of two colors; the others are letters, lower case too
  ([ENHANCED-MODES.md](ENHANCED-MODES.md), section 5). A GIME87 shows the usual four blocks.
- **Semigraphics 8, 12, 24:** the 32 x 16 text screen with a new row of 32 bytes every 3, 2 or 1 lines, so 4, 6 or 12 rows of memory for each row of characters. A byte with bit 7
  set is two blocks of one color, side by side, as in the text screen's blocks; one without is that strip of a letter, so a whole letter has to be in all 4, 6 or 12 rows. A GIME87
  shows the first row in every line.
- **8 + 8:** 8 text and 8 background colors, chosen for each character.
- **Rows of 20 bytes** (HRES 001 in graphics) are left out: a GIME87 puts them 16 bytes apart in memory, so they overlap, and GIME-TANG does the same.
- **200 lines** shows 199 at 60 Hz, as measured on a GIME87.
- **Any value in any mode:** screen start ($FF9D, $FF9E), horizontal offset ($FF9F), border ($FF9A), palette ($FFB0-$FFBF).

## Registers

The GIME registers here are write only, as on a GIME87: keep a copy to change one bit. Only while the enhanced modes are on do they read back.

### $FF90 (65424) Initialization Register 0 - INIT0

| Bit | Name | Description |
|---|---|---|
| Bit 7 | COCO | 1=CoCo 1/2 compatible mode |
| Bit 6 | MMUEN | 1=MMU enabled |
| Bit 5 | IEN | 1=GIME IRQ enabled |
| Bit 4 | FEN | 1=GIME FIRQ enabled |
| Bit 3 | MC3 | 1=RAM at $FE00-$FEFF is constant |
| Bit 2 | MC2 | 1=Standard SCS |
| Bits 1-0 | MC1-0 | ROM map: 0x=16K internal, 16K external; 10=32K internal; 11=32K external |

$4C and $CC are what BASIC writes. A program that uses GIME interrupts adds $20 or $10.

### $FF98 (65432) Video Mode Register - VMODE

| Bit | Name | Description |
|---|---|---|
| Bit 7 | BP | 1=Graphics, 0=Text |
| Bit 6 | WIDE | **Enhanced:** 1=rows of 256 or 320 bytes, with CRES 10 or 11, or of 512 or 640 with CRES 11; full border with other HRES values, and in text with HRES bit 0 = 0 (88 or 44 columns). Unused on a GIME87. The name is ours |
| Bit 5 | BPI | 1=Composite color phase invert |
| Bit 4 | MOCH | 1=Monochrome on composite |
| Bit 3 | H50 | 1=50 Hz, 0=60 Hz |
| Bits 2-0 | LPR | Lines per row: 00x=1, 010=2, 011=8, 100=9, 101=10, 110=11, 111=infinite |

### $FF99 (65433) Video Resolution Register - VRES

| Bit | Name | Description |
|---|---|---|
| Bit 7 | DV | **Enhanced:** 1=450 lines, on HDMI only. Unused on a GIME87. The name is ours |
| Bits 6-5 | LPF | Lines per field: 00=192, 01=200, 10=210 (**Enhanced**; on a GIME87 nothing starts or ends the picture), 11=225 |
| Bits 4-2 | HRES | Graphics, bytes per row: 000=16, 001=20, 010=32, 011=40, 100=64, 101=80, 110=128, 111=160. With WIDE: 000=256, 001=320, 010=512, 011=640 (both CRES 11 only), 100=176, 101=352, 110=88, 111=704 (CRES 11 only) |
| | | Text, characters per row: 0x0=32, 0x1=40, 1x0=64, 1x1=80 |
| Bits 1-0 | CRES | Graphics: 00=2 colors, 01=4, 10=16, 11=256 (**Enhanced**; on a GIME87 the whole picture is palette 0) |
| | | Text: x0=no attributes, x1=attributes |

### $FF9C-$FF9F Scroll and screen start

| Address | Name | Description |
|---|---|---|
| $FF9C (65436) | VSC | Bits 3-0: vertical fine scroll. 1111 in the CoCo 1/2 modes |
| $FF9D (65437) | Y15-Y8 | Screen start, x 2048. BASIC: $D8 for text, $C0 for graphics, $E0 in the CoCo 1/2 modes |
| $FF9E (65438) | Y7-Y0 | Screen start, x 8 |
| $FF9F (65439) | HVEN, X6-X0 | Bit 7: 1=rows 256 bytes apart. Bits 6-0: horizontal offset, x 2 bytes |

### $FF22 (65314) PIA1 port B, CoCo 1/2 modes

| Bit | Name | Description |
|---|---|---|
| Bit 7 | A/G | 1=Graphics, 0=Text |
| Bits 6-4 | GM2-0 | Graphics mode |
| Bit 3 | CSS | Color set |
| Bits 2-0 | | Not video: keep them. `POKE &HFF22,(PEEK(&HFF22) AND 7) OR value` |

### $FFC0-$FFC5 (65472-65477) SAM V0-V2, CoCo 1/2 modes

A write of any value to the address sets or clears the bit. The screen start is set the same way with $FFC6-$FFD3.

| Bit | Clear (0) | Set (1) |
|---|---|---|
| V0 | $FFC0 | $FFC1 |
| V1 | $FFC2 | $FFC3 |
| V2 | $FFC4 | $FFC5 |
