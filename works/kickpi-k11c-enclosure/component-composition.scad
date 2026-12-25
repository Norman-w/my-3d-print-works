// @assembly-name KICKPI K11C 广告机外壳总成
// @container-type assembly
dl_state = ["file", "assembly", "draft", "pre=|trial=|final=", "\u5E95\u58F3 \u002B \u9876\u76D6\uFF08PETG \u5206\u4F53\u5916\u58F3\uFF0C4\u00D7M3\u00D716 \u4FA7\u63D2\u516D\u89D2\u87BA\u6BCD\u9501\u7D27\uFF09\uFF0C\u4E3B\u677F/\u63A5\u53E3/\u6563\u70ED\u5668/\u7D27\u56FA\u4EF6\u4E3A reference \u53C2\u7167"];
part = is_undef(part) ? "" : part;
// ===== 生成段（由 @part 行算出；手改会被工作台下次保存覆盖）=====
// @part {"id":"bottom-shell","file":"parts/bottom-shell.scad","module":"k11c_bottom_shell","group":"enclosure","label":"\u5E95\u58F3\uFF08PETG \u6253\u5370\u4EF6\uFF09","color":"#3B82F6","pos":[0,0,0],"rot":[0,0,0],"external":false,"assembly":false}
// @part {"id":"top-lid","file":"parts/top-lid.scad","module":"k11c_top_lid","group":"enclosure","label":"\u9876\u76D6\uFF08PETG \u6253\u5370\u4EF6\uFF09","color":"#60A5FA","pos":[0,0,0],"rot":[0,0,0],"external":false,"assembly":false}
// @part {"id":"ref-pcb","file":"reference/parts/k11c-pcb.scad","module":"k11c_ref_pcb","group":"reference","label":"\u53C2\u8003\uFF1AK11C \u4E3B\u677F 110\u00D775\u00D71.6","color":"#1E6B45","pos":[0,0,0],"rot":[0,0,0],"external":true,"assembly":false,"role":"reference"}
// @part {"id":"ref-connectors","file":"reference/parts/k11c-connectors.scad","module":"k11c_ref_connectors","group":"reference","label":"\u53C2\u8003\uFF1A\u63A5\u53E3\u4E0E\u6309\u952E\u5305\u7EDC","color":"#C4C9D4","pos":[0,0,0],"rot":[0,0,0],"external":true,"assembly":false,"role":"reference"}
// @part {"id":"ref-heatsink-fan","file":"reference/parts/k11c-heatsink-fan.scad","module":"k11c_ref_heatsink_fan","group":"reference","label":"\u53C2\u8003\uFF1A\u6563\u70ED\u7247 \u002B 4010 \u98CE\u6247","color":"#374151","pos":[0,0,0],"rot":[0,0,0],"external":true,"assembly":false,"role":"reference"}
// @part {"id":"ref-fasteners","file":"reference/parts/m3-fasteners.scad","module":"k11c_ref_fasteners","group":"reference","label":"\u53C2\u8003\uFF1A4\u00D7M3\u00D716 \u87BA\u9489\u4E0E\u516D\u89D2\u87BA\u6BCD","color":"#D97706","pos":[0,0,0],"rot":[0,0,0],"external":true,"assembly":false,"role":"reference"}

use <parts/bottom-shell.scad>
use <parts/top-lid.scad>
use <reference/parts/k11c-pcb.scad>
use <reference/parts/k11c-connectors.scad>
use <reference/parts/k11c-heatsink-fan.scad>
use <reference/parts/m3-fasteners.scad>

module composition_part_bottom_shell(){ translate([0,0,0]) rotate([0,0,0]) k11c_bottom_shell(); }
module composition_part_top_lid(){ translate([0,0,0]) rotate([0,0,0]) k11c_top_lid(); }
module composition_part_ref_pcb(){ translate([0,0,0]) rotate([0,0,0]) k11c_ref_pcb(); }
module composition_part_ref_connectors(){ translate([0,0,0]) rotate([0,0,0]) k11c_ref_connectors(); }
module composition_part_ref_heatsink_fan(){ translate([0,0,0]) rotate([0,0,0]) k11c_ref_heatsink_fan(); }
module composition_part_ref_fasteners(){ translate([0,0,0]) rotate([0,0,0]) k11c_ref_fasteners(); }

module composition_assembly(){
 composition_part_bottom_shell();
 composition_part_top_lid();
}
module composition_pick(pick=""){
 if (pick=="" || pick=="enclosure" || pick=="bottom-shell") color("#3B82F6") composition_part_bottom_shell();
 if (pick=="" || pick=="enclosure" || pick=="top-lid") color("#60A5FA") composition_part_top_lid();
 if (pick=="" || pick=="reference" || pick=="ref-pcb") color("#1E6B45") composition_part_ref_pcb();
 if (pick=="" || pick=="reference" || pick=="ref-connectors") color("#C4C9D4") composition_part_ref_connectors();
 if (pick=="" || pick=="reference" || pick=="ref-heatsink-fan") color("#374151") composition_part_ref_heatsink_fan();
 if (pick=="" || pick=="reference" || pick=="ref-fasteners") color("#D97706") composition_part_ref_fasteners();
}
// ===== 生成段结束 =====
composition_pick(part);
